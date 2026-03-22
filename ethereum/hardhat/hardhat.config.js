/**
 * WARNING: The private keys and seed phrases below are for LOCAL TESTING ONLY.
 * They are publicly known and have no real value. Never use them on mainnet or
 * with real funds.
 *
 * @type import('hardhat/config').HardhatUserConfig
 */
module.exports = {
  solidity: "0.8.28",
  defaultNetwork: "hardhat",
  networks: {
    hardhat: {
      accounts: [
        {
          // Address: 0xa325de10A7B47d285118bfbc036963Dc312e21B8
          // Seed: lemon battle volume suspect assume orchard switch three fork fall weird service
          privateKey: "0xe2bffb8116e99d6fdf82f8c64a99826d51a5987b17fccf4093c6a514dbf90578",
          balance: "10000000000000000000000" // 10000 ETH
        },
        {
          // Address: 0xb51e180E7507dB2b644fC095ed5BFfF2E35c7eDe
          // Seed: carry clock dish town happy primary become drink gentle picnic dizzy sad
          privateKey: "0xd49959e8f06d0c6470625b12fdf7702792bd54f28411a74804ae1e16f5552be4",
          balance: "10000000000000000000000" // 10000 ETH
        }
      ]
    }
  }
};
