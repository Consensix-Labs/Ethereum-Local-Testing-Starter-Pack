FROM node:24-alpine

RUN mkdir /app

COPY ethereum/hardhat/package*.json /app/
COPY ethereum/hardhat/hardhat.config.js /app/

WORKDIR /app

RUN apk add curl libqrencode-tools

RUN npm install && \
    npm cache clean --force
