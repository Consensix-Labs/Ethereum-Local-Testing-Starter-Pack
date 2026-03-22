#!/bin/bash

set -e

# TODO: Check prerequisites (docker, docker compose, jq)

COLOR_GREEN=$'\033[0;32m'
COLOR_LIGHT_GREEN=$'\033[1;32m'
COLOR_LIGHT_BLUE=$'\033[1;34m'
COLOR_RED=$'\033[0;31m'
COLOR_WHITE=$'\033[1;37m'
COLOR_GRAY=$'\033[0;90m'
COLOR_RESET=$'\033[0m'

print_info() {
    echo -e "🔵 ${COLOR_LIGHT_BLUE}$1${COLOR_RESET}\n"
}

print_success() {
    echo -e "🟢 ${COLOR_LIGHT_GREEN}$1${COLOR_RESET}\n"
}

print_error() {
    echo -e "🔴 ${COLOR_RED}$1${COLOR_RESET}\n"
}

# Set the working directory to the script's directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_DIR="$(pwd)"
cd "$SCRIPT_DIR"

# Clean up temp files and restore the original directory on exit
cleanup() {
    rm -f "$_LAST_OUTPUT"
    cd "$ORIG_DIR" 2>/dev/null
}
trap cleanup EXIT

NODE_1_HOST="hardhat-node-1"
NODE_1_PORT=8545
NODE_2_HOST="hardhat-node-2"
NODE_2_PORT=8545

print_usage() {
cat <<END
Usage: $0 [options] <command> [args...]

Commands:
  create-account [amount]
                       Create a new funded Ethereum account
                       (default amount: 100 ETH)

  show-qr-code <words...>
                       Show a QR code for the given wallet recovery phrase

Options:
  --verbose            Enable verbose output
  --help               Show this help message
END
}

# Do not exit on unrecognized options
set +e

OPTIONS=$(getopt -o '' -l 'verbose,help' --name "$0" -q -- "$@")

if [[ $? -ne 0 ]]; then
    print_usage
    exit 1
fi

set -e

eval "set -- $OPTIONS"

OPT_VERBOSE=0

OUT='/dev/null'

while true; do
    case $1 in
        (--help)
            print_usage
            exit 0
            ;;
        (--verbose)
            OPT_VERBOSE=1
            OUT='/dev/stdout'
            shift
            ;;
        (--)
            shift
            break
            ;;
        (*)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

_run_eth_commands() {
    local COMMANDS=("$@")

    # Temporary file for capturing output of the last command
    if [ -n "$_LAST_OUTPUT" ]; then
        rm -f "$_LAST_OUTPUT"
    fi
    _LAST_OUTPUT=$(mktemp)

    for COMMAND in "${COMMANDS[@]}"; do
        if [ -z "$COMMAND" ]; then
            continue
        fi

        # If a command starts with "!", do not output it even if verbose mode
        # is enabled (hidden command, irrelevant for the user)
        if [[ "$COMMAND" == \!* ]]; then
            COMMAND="${COMMAND:1}"
        else
            # Collapse excess indentation to 4 spaces after line continuations
            local DISPLAY_CMD
            DISPLAY_CMD=$(echo "$COMMAND" | sed 's/^[[:space:]]\+/    /')
            echo -e "${COLOR_GRAY}>" \
                "${COLOR_WHITE}${DISPLAY_CMD}${COLOR_RESET}" > "$OUT"
        fi

        # If stdout is a terminal, use a different color for the command output
        if [ -t 1 ]; then
            echo -ne "${COLOR_GRAY}" > /dev/stdout
        fi

        docker compose run --rm hardhat sh -c "$COMMAND" 2>&1 \
            | tee "$_LAST_OUTPUT" > "$OUT"

        local EXIT_CODE=${PIPESTATUS[0]}

        # If output is non-empty and doesn't end with a newline, add one
        if [ -s "$_LAST_OUTPUT" ] && [ -n "$(tail -c1 "$_LAST_OUTPUT")" ]; then
            echo >> "$OUT"
        fi

        if [ -t 1 ]; then
            echo -ne "${COLOR_RESET}" > /dev/stdout
        fi

        if [ $EXIT_CODE -ne 0 ]; then
            return 1
        fi
    done
}

start_services() {
    local SERVICES=(
        "hardhat-node-1"
        "hardhat-node-2"
    )

    # Check if the services are already running
    for SERVICE in "${SERVICES[@]}"; do
        if docker compose ps --format '{{.Service}}: {{.State}}' | \
                grep -q "$SERVICE: running";
        then
            return
        else
            print_info "Starting $SERVICE..."
            docker compose up -d "$SERVICE" > /dev/null 2>&1 || \
                docker compose restart "$SERVICE" > /dev/null 2>&1
        fi
    done

    print_info "Waiting for all services to be up and running..."

    local ATTEMPT=1
    local STATUS

    while [ $ATTEMPT -le 4 ]; do
        STATUS=$(docker compose ps --format '{{.Service}}: {{.State}}')
        if echo "$STATUS" | grep -q 'hardhat-node-1: running' && \
           echo "$STATUS" | grep -q 'hardhat-node-2: running';
        then
            print_success "All services are running"
            return
        fi
        
        sleep 5
        
        ((ATTEMPT++))
    done

    print_error "Failed to start all services"
    exit 1
}

#
# Commands that are used to manage the environment
#

# Start the Hardhat Ethereum network services
start() {
    print_info "Starting Ethereum network services..."

    # Do nothing, start will be handled by the main script
    true
}

# Stop the Hardhat Ethereum network services
stop() {
    print_info "Stopping all services..."

    docker compose down --remove-orphans > /dev/null 2>&1

    if [ $? -ne 0 ]; then
        print_error "Failed to stop services"
        exit 1
    fi

    print_success "All services stopped successfully"
}

#
# Commands that are used to interact with the Ethereum network
#

# Create a new funded Ethereum account
create_account() {
    local AMOUNT="${1:-100}"

    print_info "Creating new account funded with ${AMOUNT} ETH..."

    # Generate a random 32-byte private key
    local PRIVATE_KEY="0x$(openssl rand -hex 32)"

    # Derive the Ethereum address from the private key using the hardhat
    # container's Node.js runtime (just for the elliptic curve math)
    _run_eth_commands "node -e \"
        const { ethers } = require('ethers');
        const wallet = new ethers.Wallet('${PRIVATE_KEY}');
        process.stdout.write(wallet.address + '\\\n');
    \""
    local ADDRESS=$(cat "$_LAST_OUTPUT" | tr -d '[:space:]')

    if [ -z "$ADDRESS" ]; then
        print_error "Failed to derive address from private key"
        exit 1
    fi

    # Convert the amount from ETH to wei (1 ETH = 10^18 wei)
    _run_eth_commands "node -e \"
        const { ethers } = require('ethers');
        const amountWei = ethers.parseEther('${AMOUNT}');
        process.stdout.write('0x' + amountWei.toString(16) + '\\\n');
    \""
    local AMOUNT_WEI_HEX=$(cat "$_LAST_OUTPUT" | tr -d '[:space:]')

    # Set account balance using the hardhat_setBalance JSON-RPC method
    local NODE_1_URL="http://${NODE_1_HOST}:${NODE_1_PORT}"
    _run_eth_commands "curl -s -X POST ${NODE_1_URL} \
        -H 'Content-Type: application/json' \
        -d '{
            \"jsonrpc\": \"2.0\",
            \"method\": \"hardhat_setBalance\",
            \"params\": [
                \"${ADDRESS}\",
                \"${AMOUNT_WEI_HEX}\"
            ],
            \"id\": 1
        }'"
    local RESULT=$(cat "$_LAST_OUTPUT")

    if echo "$RESULT" | jq -e '.error' > /dev/null 2>&1; then
        local ERROR_MESSAGE=$(echo "$RESULT" | jq -r '.error.message')
        print_error "Failed to set account balance: $ERROR_MESSAGE"
        exit 1
    fi

    print_success "Account created successfully"

    echo -e "  ${COLOR_WHITE}Address:${COLOR_RESET}     ${ADDRESS}"
    echo -e "  ${COLOR_WHITE}Private key:${COLOR_RESET} ${PRIVATE_KEY}"
    echo -e "  ${COLOR_WHITE}Balance:${COLOR_RESET}     ${AMOUNT} ETH"
    echo
}

#
# Other commands
#

show_qr_code() {
    local WORDS="$@"

    if [ -z "$WORDS" ]; then
        print_error "No words provided for QR code generation"
        exit 1
    fi

    docker compose run --rm hardhat \
        qrencode -o - -t ANSIUTF8 "$WORDS"

    if [ $? -ne 0 ]; then
        print_error "Failed to generate QR code"
        exit 1
    fi
}

COMMAND="$1"

# If no command is provided, show the usage
if [ -z "$COMMAND" ]; then
    print_usage
    exit 1
fi

shift

case "$COMMAND" in
    ("start")
        start
        COMMAND="nop"
        ;;
    ("stop")
        stop
        exit 0
        ;;
    ("show-qr-code")
        SKIP_SERVICES=1
        ;;
esac

if [ -z "$SKIP_SERVICES" ]; then
    start_services
fi

case "$COMMAND" in
    ("create-account")
        create_account "$@"
        ;;
    ("show-qr-code")
        show_qr_code "$@"
        ;;
    ("nop")
        # No operation, just exit successfully
        exit 0
        ;;
    (*)
        # Should not happen
        print_usage        
        ;;
esac