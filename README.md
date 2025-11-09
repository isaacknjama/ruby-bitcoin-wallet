# Ruby Bitcoin Wallet

A Rails-based Bitcoin wallet application for managing Bitcoin transactions via Bitcoin Core node integration.

## Overview

This application provides a web-based interface for Bitcoin wallet management, connecting to a Bitcoin Core node via JSON-RPC. It supports development, testing, and production environments with configurable network settings (mainnet, testnet, regtest).

## System Requirements

- **Ruby**: 3.4.7 (see `.ruby-version`)
- **Rails**: 8.1.1
- **Bitcoin Core**: v22.0 or higher (running and accessible via RPC)
- **SQLite**: 3.8.0 or higher (default database)
- **OS**: Linux, macOS, or Windows with WSL

## Bitcoin Core Node Configuration

### Development (Polar - Regtest)

The application is pre-configured to work with a Polar regtest Bitcoin node:

- **Network**: regtest
- **RPC URL**: http://127.0.0.1:18446
- **RPC User**: polaruser
- **RPC Password**: polarpass
- **P2P Port**: 19444
- **ZMQ Block**: tcp://127.0.0.1:28334
- **ZMQ Tx**: tcp://127.0.0.1:29335

### Production

For production deployment, you'll need:

- A fully synced Bitcoin Core mainnet node
- Secure RPC credentials
- Proper firewall configuration
- Consider using testnet for staging environments

## Quick Start

### 1. Clone and Install Dependencies

```bash
# Clone the repository
git clone <repository-url>
cd ruby-bitcoin-wallet

# Install Ruby dependencies
bundle install

# Install JavaScript dependencies (if needed)
# npm install or yarn install
```

### 2. Environment Configuration

```bash
# Copy environment template
cp .env.example .env

# Edit .env with your Bitcoin node credentials
# For Polar development, the defaults should work as-is
nano .env
```

**Important**: The `.env` file contains sensitive credentials and is git-ignored. Never commit it to version control.

### 3. Database Setup

```bash
# Create and migrate database
rails db:create
rails db:migrate

# Optional: Seed initial data
rails db:seed
```

### 4. Verify Bitcoin Node Connectivity

Before starting the application, verify your Bitcoin Core node is accessible:

```bash
# Quick health check (no Rails needed)
./bin/bitcoin-health

# Detailed health check via Rails
bundle exec rails bitcoin:health

# View Bitcoin configuration
bundle exec rails bitcoin:config
```

### 5. Development Setup (Regtest Only)

For development with regtest, generate initial blocks and fund your wallet:

```bash
# Generate 101 blocks to mature coinbase rewards
bundle exec rails bitcoin:setup
```

This will:

- Verify node connectivity
- Create/load the development wallet
- Generate 101 blocks (required for spending coinbase transactions)
- Display your wallet balance

### 6. Start the Application

```bash
# Development server
rails server

# Or use the development script (with asset watching)
./bin/dev
```

Visit http://localhost:3000 in your browser.

## Bitcoin Integration

### Configuration Files

- **`config/bitcoin.yml`**: Bitcoin Core connection settings per environment
- **`.env`**: Environment-specific sensitive credentials (git-ignored)
- **`config/initializers/bitcoin.rb`**: Bitcoin RPC client initialization
- **`lib/bitcoin/rpc_client.rb`**: Bitcoin Core RPC client implementation

### RPC Client Usage

The Bitcoin RPC client is available globally via `Bitcoin.rpc_client`:

```ruby
# In controllers, models, or console
Bitcoin.rpc_client.getblockchaininfo
Bitcoin.rpc_client.getbalance
Bitcoin.rpc_client.getnewaddress
Bitcoin.rpc_client.sendtoaddress(address, amount)

# Health check
Bitcoin.rpc_client.health_check
```

### Available Rake Tasks

```bash
# Health and diagnostics
rails bitcoin:health              # Check node health and connectivity
rails bitcoin:config              # Display Bitcoin configuration
rails bitcoin:balance             # Show wallet balance

# Wallet operations
rails bitcoin:newaddress          # Generate new receiving address
rails bitcoin:transactions[10]    # List recent transactions (optional count)

# Development helpers (regtest only)
rails bitcoin:generate[10]        # Generate N blocks (default: 1)
rails bitcoin:setup               # Complete development setup
```

## Development Workflow

### 1. Start Bitcoin Node (Polar)

Ensure your Polar Bitcoin node is running before starting the Rails application.

### 2. Initialize Development Wallet

```bash
# First time setup
bundle exec rails bitcoin:setup

# This generates blocks and funds your wallet
# You should see a balance of ~50 BTC (regtest coinbase rewards)
```

### 3. Testing Bitcoin Integration

```bash
# Generate a new address
rails bitcoin:newaddress[test_label]

# Get current balance
rails bitcoin:balance

# Generate more blocks (advances blockchain time)
rails bitcoin:generate[6]

# List transactions
rails bitcoin:transactions[20]
```

### 4. Rails Console Testing

```ruby
# Start Rails console
rails console

# Test RPC connection
Bitcoin.rpc_client.getblockchaininfo

# Get wallet info
Bitcoin.rpc_client.getwalletinfo

# Generate new address
address = Bitcoin.rpc_client.getnewaddress

# Send transaction (regtest)
Bitcoin.rpc_client.sendtoaddress(address, 0.1)

# Generate blocks to confirm
Bitcoin.rpc_client.generatetoaddress(6)
```

## Testing

### Running Tests

```bash
# Run full test suite
rails test

# Run specific test file
rails test test/models/wallet_test.rb

# Run system tests
rails test:system
```

### Bitcoin Integration Tests

Tests use a separate test wallet on the same regtest node. The test environment is configured in `config/bitcoin.yml` with:

- Test wallet name: `test_wallet`
- Isolated from development wallet
- Automatic cleanup between test runs

### Manual Testing Procedures

**Test 1: Node Connectivity**

```bash
./bin/bitcoin-health
# Expected: Status HEALTHY, shows network info
```

**Test 2: Wallet Creation**

```bash
rails bitcoin:setup
# Expected: Wallet created, 101 blocks generated, balance shown
```

**Test 3: Address Generation**

```bash
rails bitcoin:newaddress[test]
# Expected: New bech32 address returned
```

**Test 4: Transaction Flow**

```bash
# Get new address
ADDRESS=$(rails bitcoin:newaddress | grep "bcrt1" | tr -d '[:space:]')

# Send funds
rails runner "Bitcoin.rpc_client.sendtoaddress('$ADDRESS', 0.001)"

# Generate confirmation blocks
rails bitcoin:generate[6]

# Verify transaction
rails bitcoin:transactions
```

**Test 5: Balance Verification**

```bash
rails bitcoin:balance
# Expected: Shows confirmed and unconfirmed balances
```

## Monitoring and Observability

### Health Checks

The application includes comprehensive health monitoring:

```bash
# Standalone health check (bash)
./bin/bitcoin-health

# Rails health check (detailed)
rails bitcoin:health
```

Health checks verify:
- RPC connectivity
- Network type (regtest/testnet/mainnet)
- Blockchain sync status
- Number of peer connections
- Wallet availability
- Warning flags

### Logging

Bitcoin RPC interactions are logged in development:

```bash
# View logs
tail -f log/development.log | grep Bitcoin
```

Enable detailed RPC debugging:
```bash
# In .env
BITCOIN_RPC_DEBUG=true
```

## Troubleshooting

### Cannot Connect to Bitcoin Node

**Error**: `Cannot connect to Bitcoin node: Connection refused`

**Solutions**:
1. Verify Bitcoin Core is running: `bitcoin-cli -regtest getblockchaininfo`
2. Check RPC port is correct in `.env`: `BITCOIN_RPC_PORT=18446`
3. Verify firewall allows localhost connections
4. Test with curl: `curl --user polaruser:polarpass --data-binary '{"jsonrpc":"1.0","id":"test","method":"getblockchaininfo","params":[]}' -H 'content-type: text/plain;' http://127.0.0.1:18446/`

### Authentication Failed

**Error**: `Bitcoin RPC authentication failed`

**Solutions**:
1. Verify credentials in `.env` match Bitcoin Core configuration
2. For Polar: default is `polaruser` / `polarpass`
3. Check Bitcoin Core `bitcoin.conf` or Polar node settings

### Wallet Not Found

**Error**: `Wallet not found` or `does not exist`

**Solutions**:
1. Create wallet: `rails runner "Bitcoin.rpc_client.createwallet('development_wallet', true)"`
2. Load existing wallet: `rails runner "Bitcoin.rpc_client.loadwallet('development_wallet')"`
3. Run setup: `rails bitcoin:setup`

### Insufficient Funds (Regtest)

**Error**: Insufficient funds for transaction

**Solutions**:
1. Generate blocks to mature coinbase: `rails bitcoin:generate[101]`
2. Wait 100 blocks after mining before spending coinbase rewards
3. Check balance: `rails bitcoin:balance`

### Blocks Not Generating

**Issue**: `generatetoaddress` not working

**Solutions**:
1. Verify network is regtest: `rails bitcoin:config`
2. Only regtest supports instant block generation
3. For testnet/mainnet, blocks are mined by the network

## Production Deployment

### Security Considerations

1. **Never expose RPC credentials**: Use environment variables, never hardcode
2. **Firewall RPC port**: Only allow localhost or trusted IPs
3. **Use HTTPS**: Always use SSL/TLS in production
4. **Wallet encryption**: Encrypt production wallets with `encryptwallet`
5. **Regular backups**: Backup wallet.dat and private keys securely
6. **Monitor logs**: Set up alerting for unusual activity

### Production Checklist

- [ ] Bitcoin Core fully synced on mainnet
- [ ] RPC accessible only from application server
- [ ] Strong, unique RPC credentials set
- [ ] Wallet encrypted with strong passphrase
- [ ] Automatic wallet backups configured
- [ ] Monitoring and alerting set up
- [ ] Log aggregation configured
- [ ] Disaster recovery plan documented
- [ ] Security audit completed
- [ ] Rate limiting on RPC calls implemented

### Environment Variables

Required for production:

```bash
BITCOIN_RPC_HOST=127.0.0.1
BITCOIN_RPC_PORT=8332  # mainnet default
BITCOIN_RPC_USER=<secure-username>
BITCOIN_RPC_PASSWORD=<secure-password>
BITCOIN_WALLET_NAME=production_wallet
SECRET_KEY_BASE=<rails-secret>
```

## Cost and Performance Considerations

### Infrastructure Costs

- **Bitcoin Core Node**: ~500GB disk space (mainnet), 8GB+ RAM recommended
- **Indexing**: txindex adds ~100GB, significantly improves performance
- **Bandwidth**: ~20GB/month for full node operation
- **Monitoring**: Recommended Grafana/Prometheus setup: ~2GB RAM

### Performance Optimization

1. **Enable txindex**: Faster transaction lookups
2. **Increase dbcache**: Faster sync and better performance
3. **Use SSD storage**: 10x faster than HDD
4. **Connection pooling**: Reuse RPC connections
5. **Caching**: Cache frequently accessed blockchain data

### Operational Metrics

Monitor these key metrics:
- RPC response time (target: <100ms for local node)
- Blockchain sync status (must be fully synced)
- Peer connection count (recommend: 8+ peers)
- Wallet transaction processing time
- Memory usage of Bitcoin Core (typically 2-8GB)

## Architecture

### Application Structure

```
ruby-bitcoin-wallet/
├── app/
│   ├── controllers/      # Rails controllers
│   ├── models/          # ActiveRecord models
│   └── views/           # View templates
├── config/
│   ├── bitcoin.yml      # Bitcoin Core configuration
│   ├── database.yml     # Database configuration
│   └── initializers/
│       └── bitcoin.rb   # Bitcoin RPC client initialization
├── lib/
│   ├── bitcoin/
│   │   └── rpc_client.rb  # Bitcoin Core RPC client
│   └── tasks/
│       └── bitcoin.rake   # Bitcoin rake tasks
├── bin/
│   └── bitcoin-health     # Standalone health check script
└── .env                   # Environment variables (git-ignored)
```

### Bitcoin Integration Flow

1. **Initialization**: `config/initializers/bitcoin.rb` loads configuration and creates RPC client
2. **Configuration**: `config/bitcoin.yml` defines network-specific settings
3. **RPC Client**: `lib/bitcoin/rpc_client.rb` handles all Bitcoin Core communication
4. **Global Access**: `Bitcoin.rpc_client` available throughout application
5. **Wallet Management**: Automatic wallet loading/creation on startup

## Contributing

1. Fork the repository
2. Create a feature branch: `git checkout -b feature/my-feature`
3. Make your changes with tests
4. Run tests: `rails test`
5. Run linter: `bundle exec rubocop`
6. Commit changes: `git commit -am 'Add feature'`
7. Push to branch: `git push origin feature/my-feature`
8. Open a pull request

## License

See LICENSE file for details.

## Support

For issues and questions:
- GitHub Issues: <repository-url>/issues
- Documentation: See inline code comments and YARD docs

## Resources

- [Bitcoin Core RPC Documentation](https://developer.bitcoin.org/reference/rpc/)
- [Rails Guides](https://guides.rubyonrails.org/)
- [Polar Lightning Network](https://lightningpolar.com/)
- [Bitcoin Developer Guide](https://developer.bitcoin.org/devguide/)
