# README-SUBMISSION

## Candidate Information

**Name:** Adil Ahmed
**Email:** Adildigital.dev@gmail.com

---

## Project Information

**QuestEscrow Contract Address:**
`0x5FbDB2315678afecb367f032d93F642f64180aa3`

**MOCK USDC Address:**
`0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512`

**GitHub Repository URL:**
`https://github.com/devadildigital/home-task-assessment.git`

---

## How to Run the Project

### 1. Install Dependencies

From the repository root:

```bash
npm install
```

### 2. Start the Local Hardhat Network

Open Terminal 1:

```bash
npm run contracts:node
```

### 3. Deploy Smart Contracts

Open Terminal 2:

```bash
npm run contracts:deploy
```

Copy the generated contract addresses into `.env.local`:

```env
NEXT_PUBLIC_QUEST_ESCROW_ADDRESS=
NEXT_PUBLIC_MOCK_USDC_ADDRESS=
NEXT_PUBLIC_CHAIN_ID=
NEXT_PUBLIC_RPC_URL=
```

### 4. Start the Frontend

Open Terminal 3:

```bash
npm run dev
```

Open:

```text
http://localhost:3000
```

### 5. Configure MetaMask

Add a custom network:

* Network Name: Hardhat Local
* RPC URL: http://127.0.0.1:8545
* Chain ID: 31337
* Currency Symbol: ETH

Import two Hardhat accounts using the private keys displayed by `npm run contracts:node`.

---

## Screenshots

Screenshots demonstrating the completed functionality are available in:

```text
assets/
```

Suggested screenshots:

* Wallet 1 & 2 connectivity
* Wallet 1 & 2 connected
* Post Quest
* Accept Quest
* Submit Quest
* Approve Quest
* Quest List

---
