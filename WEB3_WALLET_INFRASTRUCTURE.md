# Web3 Wallet Management and Transaction Infrastructure

Complete wallet management and transaction infrastructure for EVM-compatible blockchains.

## Features

### ✅ Implemented

- **Multi-Wallet Management**
  - Create new wallets with HD mnemonic phrases
  - Import wallets from private keys
  - Import wallets from mnemonic phrases
  - HD wallet derivation (BIP44)
  - Address validation

- **Transaction Management**
  - Build and sign legacy transactions
  - Build and sign EIP-1559 transactions
  - Broadcast signed transactions
  - Transaction status monitoring
  - Wait for transaction confirmation
  - Get transaction details and receipts

- **Gas Management**
  - Gas limit estimation with automatic buffer
  - Current gas price retrieval (legacy and EIP-1559)
  - Fee history analysis
  - Cost calculation utilities
  - Wei/Gwei conversion helpers

- **Balance Monitoring**
  - Native token balance checking
  - Multi-chain balance queries
  - ERC-20 token balance checking
  - Batch token balance queries
  - Transaction count (nonce) retrieval

- **Multi-Chain Support**
  - Ethereum Mainnet
  - Sepolia Testnet
  - Goerli Testnet
  - Polygon (Mainnet & Mumbai)
  - Arbitrum One
  - Optimism
  - Base
  - Easy addition of new chains

## Architecture

### Core Modules

Located in `lux/lib/lux/web3/`:

1. **`chain.ex`** - Multi-chain configuration and management
2. **`wallet.ex`** - Wallet creation, import, and HD derivation
3. **`transaction.ex`** - Transaction building, signing, and broadcasting
4. **`gas.ex`** - Gas estimation and fee management
5. **`balance.ex`** - Balance monitoring across chains

### Prisms

Located in `lux/lib/lux/prisms/`:

1. **`create_wallet_prism.ex`** - Create/import wallets through Prism interface
2. **`send_transaction_prism.ex`** - Send transactions with automatic gas estimation
3. **`estimate_gas_prism.ex`** - Estimate gas costs and get current prices

### Integration

All modules use Python interop (`Lux.Python`) to leverage the mature `web3.py` library for blockchain interactions. This provides:
- Battle-tested Web3 functionality
- Extensive EVM compatibility
- Secure transaction signing
- HD wallet support via `eth_account`

## Usage Examples

### Creating a Wallet

```elixir
# Using the module directly
{:ok, wallet} = Lux.Web3.Wallet.create()
# => %{
#   "address" => "0x...",
#   "private_key" => "0x...",
#   "public_key" => "0x...",
#   "mnemonic" => "word1 word2 ..."
# }

# Using the Prism
{:ok, result} = Lux.Prisms.CreateWalletPrism.run(%{action: "create"})
```

### Importing from Mnemonic

```elixir
# Import first account
{:ok, wallet} = Lux.Web3.Wallet.from_mnemonic(
  "word1 word2 word3 ...",
  "m/44'/60'/0'/0/0"
)

# Derive multiple accounts
{:ok, accounts} = Lux.Web3.Wallet.derive_accounts(
  "word1 word2 word3 ...",
  5  # number of accounts
)
```

### Checking Balances

```elixir
# Single chain balance
{:ok, balance} = Lux.Web3.Balance.get_balance(
  "0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb",
  "ethereum"
)
# => %{"balance_wei" => "...", "balance" => 1.5, "symbol" => "ETH"}

# Multi-chain balance
{:ok, balances} = Lux.Web3.Balance.get_multi_chain_balance(
  "0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb",
  ["ethereum", "polygon", "arbitrum"]
)

# ERC-20 token balance
{:ok, token_balance} = Lux.Web3.Balance.get_token_balance(
  "0x...",  # wallet address
  "0xdac17f958d2ee523a2206206994597c13d831ec7",  # USDT contract
  "ethereum"
)
```

### Estimating Gas

```elixir
# Estimate gas for a transaction
{:ok, estimate} = Lux.Web3.Gas.estimate_gas(%{
  from: "0x...",
  to: "0x...",
  value: "1000000000000000000",
  chain: "ethereum"
})
# => %{
#   "gas_limit" => 25200,  # with 20% buffer
#   "gas_estimate" => 21000
# }

# Get current gas prices
{:ok, prices} = Lux.Web3.Gas.get_gas_price("ethereum")
# => %{
#   "legacy_gas_price" => "20000000000",
#   "max_fee_per_gas" => "25000000000",
#   "max_priority_fee_per_gas" => "2000000000",
#   "supports_eip1559" => true
# }

# Using the Prism
{:ok, result} = Lux.Prisms.EstimateGasPrism.run(%{
  action: "estimate_transaction",
  from: "0x...",
  to: "0x...",
  value: "1000000000000000000"
})
```

### Sending Transactions

```elixir
# Build, sign, and broadcast an EIP-1559 transaction
{:ok, signed_tx} = Lux.Web3.Transaction.build_eip1559(%{
  from: "0x...",
  to: "0x...",
  value: "1000000000000000000",
  private_key: "0x...",
  chain: "ethereum"
})

{:ok, %{"transaction_hash" => tx_hash}} = 
  Lux.Web3.Transaction.broadcast(signed_tx["signed_transaction"], "ethereum")

# Wait for confirmation
{:ok, receipt} = Lux.Web3.Transaction.wait_for_confirmation(
  tx_hash,
  "ethereum",
  300  # timeout in seconds
)

# Or use the Prism to do it all at once
{:ok, result} = Lux.Prisms.SendTransactionPrism.run(%{
  from: "0x...",
  to: "0x...",
  value: "1000000000000000000",
  private_key: "0x...",
  chain: "ethereum",
  transaction_type: "eip1559",
  wait_for_confirmation: true
})
# => %{
#   "transaction_hash" => "0x...",
#   "status" => "confirmed",
#   "block_number" => 12345678,
#   "explorer_url" => "https://etherscan.io/tx/0x..."
# }
```

### Chain Management

```elixir
# Get chain configuration
{:ok, chain} = Lux.Web3.Chain.get("polygon")
# => %Lux.Web3.Chain{
#   name: "Polygon Mainnet",
#   chain_id: 137,
#   rpc_url: "https://...",
#   explorer_url: "https://polygonscan.com",
#   native_currency: %{symbol: "MATIC", ...}
# }

# List supported chains
chains = Lux.Web3.Chain.list_supported()
# => ["ethereum", "polygon", "arbitrum", "optimism", "base", ...]

# Get chain by ID
{:ok, chain} = Lux.Web3.Chain.get_by_chain_id(137)
```

## Configuration

Requires Alchemy API key in configuration:

```elixir
# config/config.exs
config :lux,
  alchemy_api_key: System.get_env("ALCHEMY_API_KEY")
```

## Testing

```bash
# Run all tests
mix test

# Run only unit tests (no RPC required)
mix test --exclude integration

# Run integration tests (requires RPC access)
mix test --only integration
```

Tests are located in `lux/test/unit/lux/web3/`:
- `chain_test.exs` - Chain configuration tests
- `wallet_test.exs` - Wallet creation and import tests (integration)
- `gas_test.exs` - Gas estimation and utility tests

## Security Considerations

### Private Key Handling

1. **Never log private keys** - Private keys are only returned in wallet creation responses and should be immediately secured by the user
2. **Memory safety** - Private keys are passed through Python interop but never persisted
3. **Secure storage** - Users are responsible for securely storing private keys and mnemonics

### Best Practices

1. **Use HD wallets** - Generate one mnemonic and derive multiple accounts
2. **Test on testnets first** - Always test with Sepolia/Goerli before mainnet
3. **Verify transactions** - Use `wait_for_confirmation` to ensure transaction success
4. **Gas estimation buffer** - Automatic 20% buffer prevents out-of-gas errors
5. **EIP-1559 recommended** - Use EIP-1559 transactions when supported for better fee management

### Mnemonic Phrase Security

- **12 or 24 words** - Standard BIP39 mnemonic phrases
- **Secure generation** - Uses cryptographically secure random number generation
- **User responsibility** - Users must backup and secure their mnemonic phrases
- **Unaudited features warning** - Uses `Account.enable_unaudited_hdwallet_features()` from eth_account

## Adding New Chains

Add to `@supported_chains` in `lux/lib/lux/web3/chain.ex`:

```elixir
"new_chain" => %{
  name: "New Chain Name",
  chain_id: 12345,
  rpc_url_template: "https://rpc.newchain.io/{api_key}",
  explorer_url: "https://explorer.newchain.io",
  native_currency: %{name: "Token Name", symbol: "TKN", decimals: 18}
}
```

## Future Enhancements

Potential additions (not in scope for this issue):

- Transaction queue management with priority ordering
- Transaction history tracking and indexing
- Smart contract interaction helpers
- Multi-sig wallet support
- Hardware wallet integration
- Transaction simulation before sending
- MEV protection (Flashbots integration)
- Gas price optimization strategies
- Batch transaction support

## Dependencies

- **Elixir**: 1.14+
- **Lux Framework**: Core framework with Python interop
- **Python**: 3.8+ (for web3.py)
- **web3.py**: ^6.0.0
- **eth-account**: ^0.10.0

## Related Files

- Core modules: `lux/lib/lux/web3/*.ex`
- Prisms: `lux/lib/lux/prisms/*_prism.ex`
- Tests: `lux/test/unit/lux/web3/*_test.exs`
- Existing reference: `lux/lib/lux/prisms/eth_balance_prism.ex`

## Contributing

When adding new functionality:

1. Follow existing patterns in the codebase
2. Use Python interop for Web3 operations
3. Add comprehensive tests
4. Update this documentation
5. Follow Lux Prism patterns for user-facing features

## License

Same as the Lux framework.
