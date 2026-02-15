defmodule Lux.Web3.Transaction do
  @moduledoc """
  Transaction building, signing, and broadcasting.
  
  Provides functionality for:
  - Building transactions (legacy and EIP-1559)
  - Signing transactions with private keys
  - Broadcasting signed transactions
  - Transaction status monitoring
  - Transaction history tracking
  - Transaction queue management
  """

  import Lux.Python
  require Lux.Python

  alias Lux.Web3.{Chain, Gas}

  @type transaction_params :: %{
          from: String.t(),
          to: String.t(),
          value: String.t() | integer(),
          data: String.t(),
          gas_limit: integer(),
          chain: String.t(),
          private_key: String.t()
        }

  @doc """
  Build and sign a legacy transaction.
  
  ## Parameters
  - params: Map containing transaction parameters
    - from: Sender address
    - to: Recipient address
    - value: Amount in Wei (default: "0")
    - data: Transaction data (default: "0x")
    - gas_limit: Gas limit (optional, will estimate if not provided)
    - gas_price: Gas price in Wei (optional, will fetch if not provided)
    - nonce: Transaction nonce (optional, will fetch if not provided)
    - chain: Chain name (default: "ethereum")
    - private_key: Private key for signing
  
  ## Examples
  
      iex> Lux.Web3.Transaction.build_legacy(%{
      ...>   from: "0x...",
      ...>   to: "0x...",
      ...>   value: "1000000000000000000",
      ...>   private_key: "0x..."
      ...> })
      {:ok, %{
        signed_transaction: "0x...",
        transaction_hash: "0x..."
      }}
  """
  def build_legacy(params) do
    chain = Map.get(params, :chain, "ethereum")

    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, %{"success" => true}} <- Lux.Python.import_package("eth_account"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- build_legacy_internal(params, chain_config) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import required packages: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_legacy_internal(params, chain_config) do
    result =
      python variables: %{
               params: params,
               rpc_url: chain_config.rpc_url,
               chain_id: chain_config.chain_id
             } do
        ~PY"""
        from web3 import Web3
        from eth_account import Account
        
        def build_legacy_transaction(params, rpc_url, chain_id):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                from_addr = w3.to_checksum_address(params['from'])
                to_addr = w3.to_checksum_address(params['to']) if params.get('to') else None
                
                # Get nonce if not provided
                nonce = params.get('nonce')
                if nonce is None:
                    nonce = w3.eth.get_transaction_count(from_addr)
                
                # Build transaction dict
                transaction = {
                    'from': from_addr,
                    'nonce': nonce,
                    'chainId': chain_id
                }
                
                if to_addr:
                    transaction['to'] = to_addr
                
                # Handle value
                value = params.get('value', '0')
                if isinstance(value, str):
                    transaction['value'] = int(value) if value != '0' else 0
                else:
                    transaction['value'] = value
                
                # Handle data
                data = params.get('data', '0x')
                if data and data != '0x':
                    transaction['data'] = data
                
                # Get gas price if not provided
                gas_price = params.get('gas_price')
                if gas_price is None:
                    gas_price = w3.eth.gas_price
                else:
                    gas_price = int(gas_price) if isinstance(gas_price, str) else gas_price
                transaction['gasPrice'] = gas_price
                
                # Estimate gas if not provided
                gas_limit = params.get('gas_limit')
                if gas_limit is None:
                    gas_limit = w3.eth.estimate_gas(transaction)
                    gas_limit = int(gas_limit * 1.2)  # Add 20% buffer
                transaction['gas'] = gas_limit
                
                # Sign transaction
                private_key = params['private_key']
                if private_key.startswith('0x'):
                    private_key = private_key[2:]
                
                signed_txn = Account.sign_transaction(transaction, private_key)
                
                return {
                    "signed_transaction": signed_txn.rawTransaction.hex(),
                    "transaction_hash": signed_txn.hash.hex(),
                    "transaction": {
                        "from": from_addr,
                        "to": to_addr,
                        "value": str(transaction['value']),
                        "gas": gas_limit,
                        "gasPrice": str(gas_price),
                        "nonce": nonce,
                        "chainId": chain_id
                    }
                }
            except Exception as e:
                return {"error": f"Failed to build transaction: {str(e)}"}
        
        result = build_legacy_transaction(params, rpc_url, chain_id)
        result
        """
      end

    if Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end

  @doc """
  Build and sign an EIP-1559 transaction.
  
  ## Parameters
  - params: Map containing transaction parameters
    - from: Sender address
    - to: Recipient address
    - value: Amount in Wei (default: "0")
    - data: Transaction data (default: "0x")
    - gas_limit: Gas limit (optional, will estimate if not provided)
    - max_fee_per_gas: Max fee per gas (optional, will calculate if not provided)
    - max_priority_fee_per_gas: Priority fee (optional, will fetch if not provided)
    - nonce: Transaction nonce (optional, will fetch if not provided)
    - chain: Chain name (default: "ethereum")
    - private_key: Private key for signing
  
  ## Examples
  
      iex> Lux.Web3.Transaction.build_eip1559(%{
      ...>   from: "0x...",
      ...>   to: "0x...",
      ...>   value: "1000000000000000000",
      ...>   private_key: "0x..."
      ...> })
      {:ok, %{
        signed_transaction: "0x...",
        transaction_hash: "0x..."
      }}
  """
  def build_eip1559(params) do
    chain = Map.get(params, :chain, "ethereum")

    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, %{"success" => true}} <- Lux.Python.import_package("eth_account"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- build_eip1559_internal(params, chain_config) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import required packages: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_eip1559_internal(params, chain_config) do
    result =
      python variables: %{
               params: params,
               rpc_url: chain_config.rpc_url,
               chain_id: chain_config.chain_id
             } do
        ~PY"""
        from web3 import Web3
        from eth_account import Account
        
        def build_eip1559_transaction(params, rpc_url, chain_id):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                from_addr = w3.to_checksum_address(params['from'])
                to_addr = w3.to_checksum_address(params['to']) if params.get('to') else None
                
                # Get nonce if not provided
                nonce = params.get('nonce')
                if nonce is None:
                    nonce = w3.eth.get_transaction_count(from_addr)
                
                # Build transaction dict
                transaction = {
                    'from': from_addr,
                    'nonce': nonce,
                    'chainId': chain_id
                }
                
                if to_addr:
                    transaction['to'] = to_addr
                
                # Handle value
                value = params.get('value', '0')
                if isinstance(value, str):
                    transaction['value'] = int(value) if value != '0' else 0
                else:
                    transaction['value'] = value
                
                # Handle data
                data = params.get('data', '0x')
                if data and data != '0x':
                    transaction['data'] = data
                
                # Get fee data
                latest_block = w3.eth.get_block('latest')
                base_fee = latest_block.get('baseFeePerGas', w3.eth.gas_price)
                
                # Get max priority fee if not provided
                max_priority_fee = params.get('max_priority_fee_per_gas')
                if max_priority_fee is None:
                    try:
                        max_priority_fee = w3.eth.max_priority_fee
                    except:
                        max_priority_fee = Web3.to_wei(2, 'gwei')
                else:
                    max_priority_fee = int(max_priority_fee) if isinstance(max_priority_fee, str) else max_priority_fee
                
                transaction['maxPriorityFeePerGas'] = max_priority_fee
                
                # Calculate max fee if not provided
                max_fee_per_gas = params.get('max_fee_per_gas')
                if max_fee_per_gas is None:
                    max_fee_per_gas = base_fee + max_priority_fee + (base_fee // 10)
                else:
                    max_fee_per_gas = int(max_fee_per_gas) if isinstance(max_fee_per_gas, str) else max_fee_per_gas
                
                transaction['maxFeePerGas'] = max_fee_per_gas
                
                # Estimate gas if not provided
                gas_limit = params.get('gas_limit')
                if gas_limit is None:
                    gas_limit = w3.eth.estimate_gas(transaction)
                    gas_limit = int(gas_limit * 1.2)  # Add 20% buffer
                transaction['gas'] = gas_limit
                
                # Sign transaction
                private_key = params['private_key']
                if private_key.startswith('0x'):
                    private_key = private_key[2:]
                
                signed_txn = Account.sign_transaction(transaction, private_key)
                
                return {
                    "signed_transaction": signed_txn.rawTransaction.hex(),
                    "transaction_hash": signed_txn.hash.hex(),
                    "transaction": {
                        "from": from_addr,
                        "to": to_addr,
                        "value": str(transaction['value']),
                        "gas": gas_limit,
                        "maxFeePerGas": str(max_fee_per_gas),
                        "maxPriorityFeePerGas": str(max_priority_fee),
                        "nonce": nonce,
                        "chainId": chain_id
                    }
                }
            except Exception as e:
                return {"error": f"Failed to build EIP-1559 transaction: {str(e)}"}
        
        result = build_eip1559_transaction(params, rpc_url, chain_id)
        result
        """
      end

    if Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end

  @doc """
  Broadcast a signed transaction.
  
  ## Parameters
  - signed_transaction: Hex-encoded signed transaction
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Transaction.broadcast("0x...", "ethereum")
      {:ok, %{transaction_hash: "0x..."}}
  """
  def broadcast(signed_transaction, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- broadcast_internal(signed_transaction, chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp broadcast_internal(signed_transaction, rpc_url) do
    result =
      python variables: %{signed_transaction: signed_transaction, rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def broadcast_transaction(signed_tx, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                # Add 0x prefix if missing
                if not signed_tx.startswith('0x'):
                    signed_tx = '0x' + signed_tx
                
                tx_hash = w3.eth.send_raw_transaction(signed_tx)
                
                return {
                    "transaction_hash": tx_hash.hex()
                }
            except Exception as e:
                return {"error": f"Failed to broadcast transaction: {str(e)}"}
        
        result = broadcast_transaction(signed_transaction, rpc_url)
        result
        """
      end

    if Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end

  @doc """
  Get transaction receipt.
  
  ## Parameters
  - transaction_hash: Transaction hash
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Transaction.get_receipt("0x...")
      {:ok, %{
        status: 1,
        block_number: 12345678,
        gas_used: 21000
      }}
  """
  def get_receipt(transaction_hash, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_receipt_internal(transaction_hash, chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_receipt_internal(transaction_hash, rpc_url) do
    result =
      python variables: %{transaction_hash: transaction_hash, rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def get_transaction_receipt(tx_hash, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                receipt = w3.eth.get_transaction_receipt(tx_hash)
                
                if receipt is None:
                    return {"error": "Transaction not found or not yet mined"}
                
                return {
                    "transaction_hash": receipt['transactionHash'].hex(),
                    "block_number": receipt['blockNumber'],
                    "block_hash": receipt['blockHash'].hex(),
                    "from": receipt['from'],
                    "to": receipt.get('to'),
                    "gas_used": receipt['gasUsed'],
                    "cumulative_gas_used": receipt['cumulativeGasUsed'],
                    "status": receipt['status'],
                    "contract_address": receipt.get('contractAddress'),
                    "logs_count": len(receipt['logs'])
                }
            except Exception as e:
                return {"error": f"Failed to get receipt: {str(e)}"}
        
        result = get_transaction_receipt(transaction_hash, rpc_url)
        result
        """
      end

    if Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end

  @doc """
  Wait for transaction confirmation.
  
  ## Parameters
  - transaction_hash: Transaction hash
  - chain: Chain name (default: "ethereum")
  - timeout: Timeout in seconds (default: 300)
  - poll_interval: Polling interval in seconds (default: 2)
  
  ## Examples
  
      iex> Lux.Web3.Transaction.wait_for_confirmation("0x...")
      {:ok, %{status: 1, block_number: 12345678}}
  """
  def wait_for_confirmation(transaction_hash, chain \\ "ethereum", timeout \\ 300, poll_interval \\ 2) do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <-
           wait_for_confirmation_internal(transaction_hash, chain_config.rpc_url, timeout, poll_interval) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp wait_for_confirmation_internal(transaction_hash, rpc_url, timeout, poll_interval) do
    result =
      python variables: %{
               transaction_hash: transaction_hash,
               rpc_url: rpc_url,
               timeout: timeout,
               poll_interval: poll_interval
             } do
        ~PY"""
        from web3 import Web3
        import time
        
        def wait_for_confirmation(tx_hash, rpc_url, timeout, poll_interval):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                start_time = time.time()
                
                while time.time() - start_time < timeout:
                    try:
                        receipt = w3.eth.get_transaction_receipt(tx_hash)
                        
                        if receipt is not None:
                            return {
                                "transaction_hash": receipt['transactionHash'].hex(),
                                "block_number": receipt['blockNumber'],
                                "status": receipt['status'],
                                "gas_used": receipt['gasUsed'],
                                "confirmed": True
                            }
                    except:
                        pass
                    
                    time.sleep(poll_interval)
                
                return {"error": "Transaction confirmation timeout"}
            except Exception as e:
                return {"error": f"Failed to wait for confirmation: {str(e)}"}
        
        result = wait_for_confirmation(transaction_hash, rpc_url, timeout, poll_interval)
        result
        """
      end

    if Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end

  @doc """
  Get transaction by hash.
  
  ## Parameters
  - transaction_hash: Transaction hash
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Transaction.get_transaction("0x...")
      {:ok, %{
        from: "0x...",
        to: "0x...",
        value: "1000000000000000000",
        ...
      }}
  """
  def get_transaction(transaction_hash, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_transaction_internal(transaction_hash, chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_transaction_internal(transaction_hash, rpc_url) do
    result =
      python variables: %{transaction_hash: transaction_hash, rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def get_transaction(tx_hash, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                tx = w3.eth.get_transaction(tx_hash)
                
                if tx is None:
                    return {"error": "Transaction not found"}
                
                result = {
                    "transaction_hash": tx['hash'].hex(),
                    "block_number": tx.get('blockNumber'),
                    "from": tx['from'],
                    "to": tx.get('to'),
                    "value": str(tx['value']),
                    "gas": tx['gas'],
                    "nonce": tx['nonce'],
                    "input": tx['input']
                }
                
                # Add gas price info (legacy or EIP-1559)
                if 'gasPrice' in tx and tx['gasPrice']:
                    result['gas_price'] = str(tx['gasPrice'])
                    result['type'] = 'legacy'
                elif 'maxFeePerGas' in tx and tx['maxFeePerGas']:
                    result['max_fee_per_gas'] = str(tx['maxFeePerGas'])
                    result['max_priority_fee_per_gas'] = str(tx.get('maxPriorityFeePerGas', 0))
                    result['type'] = 'eip1559'
                
                return result
            except Exception as e:
                return {"error": f"Failed to get transaction: {str(e)}"}
        
        result = get_transaction(transaction_hash, rpc_url)
        result
        """
      end

    if Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end
end
