defmodule Lux.Web3.Gas do
  @moduledoc """
  Gas estimation and fee management for EVM transactions.
  
  Provides utilities for:
  - Estimating gas limits for transactions
  - Calculating gas fees (legacy and EIP-1559)
  - Getting current gas prices
  - Fee history analysis
  """

  import Lux.Python
  require Lux.Python

  alias Lux.Web3.Chain

  @doc """
  Estimate gas limit for a transaction.
  
  ## Parameters
  - from: Sender address
  - to: Recipient address
  - value: Amount in Wei (default: "0")
  - data: Transaction data (default: "0x")
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Gas.estimate_gas(%{
      ...>   from: "0x...",
      ...>   to: "0x...",
      ...>   value: "1000000000000000000"
      ...> })
      {:ok, %{gas_limit: 21000}}
  """
  def estimate_gas(params) do
    from = Map.get(params, :from)
    to = Map.get(params, :to)
    value = Map.get(params, :value, "0")
    data = Map.get(params, :data, "0x")
    chain = Map.get(params, :chain, "ethereum")

    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- estimate_gas_internal(from, to, value, data, chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp estimate_gas_internal(from, to, value, data, rpc_url) do
    result =
      python variables: %{from: from, to: to, value: value, data: data, rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def estimate_gas(from_addr, to_addr, value, data, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                transaction = {}
                if from_addr:
                    transaction['from'] = w3.to_checksum_address(from_addr)
                if to_addr:
                    transaction['to'] = w3.to_checksum_address(to_addr)
                if value and value != "0":
                    transaction['value'] = int(value)
                if data and data != "0x":
                    transaction['data'] = data
                
                gas_estimate = w3.eth.estimate_gas(transaction)
                
                # Add 20% buffer for safety
                gas_limit = int(gas_estimate * 1.2)
                
                return {
                    "gas_limit": gas_limit,
                    "gas_estimate": gas_estimate
                }
            except Exception as e:
                return {"error": f"Failed to estimate gas: {str(e)}"}
        
        result = estimate_gas(from, to, value, data, rpc_url)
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
  Get current gas prices for a chain.
  
  Returns both legacy gas price and EIP-1559 fee data.
  
  ## Parameters
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Gas.get_gas_price("ethereum")
      {:ok, %{
        legacy_gas_price: "20000000000",
        max_fee_per_gas: "25000000000",
        max_priority_fee_per_gas: "2000000000",
        base_fee_per_gas: "18000000000"
      }}
  """
  def get_gas_price(chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_gas_price_internal(chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_gas_price_internal(rpc_url) do
    result =
      python variables: %{rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def get_gas_price(rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                # Get legacy gas price
                legacy_gas_price = w3.eth.gas_price
                
                result = {
                    "legacy_gas_price": str(legacy_gas_price)
                }
                
                # Try to get EIP-1559 fee data
                try:
                    latest_block = w3.eth.get_block('latest')
                    base_fee = latest_block.get('baseFeePerGas')
                    
                    if base_fee:
                        # Get max priority fee (tip)
                        max_priority_fee = w3.eth.max_priority_fee
                        
                        # Calculate max fee per gas (base fee + priority fee + buffer)
                        max_fee = base_fee + max_priority_fee + (base_fee // 10)
                        
                        result["base_fee_per_gas"] = str(base_fee)
                        result["max_priority_fee_per_gas"] = str(max_priority_fee)
                        result["max_fee_per_gas"] = str(max_fee)
                        result["supports_eip1559"] = True
                    else:
                        result["supports_eip1559"] = False
                except:
                    result["supports_eip1559"] = False
                
                return result
            except Exception as e:
                return {"error": f"Failed to get gas price: {str(e)}"}
        
        result = get_gas_price(rpc_url)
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
  Get fee history for a chain.
  
  ## Parameters
  - block_count: Number of blocks to analyze (default: 10)
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Gas.get_fee_history(10, "ethereum")
      {:ok, %{
        base_fee_per_gas: [...],
        gas_used_ratio: [...],
        reward: [...]
      }}
  """
  def get_fee_history(block_count \\ 10, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_fee_history_internal(block_count, chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_fee_history_internal(block_count, rpc_url) do
    result =
      python variables: %{block_count: block_count, rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def get_fee_history(block_count, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                # Get fee history
                fee_history = w3.eth.fee_history(block_count, 'latest', [25, 50, 75])
                
                return {
                    "oldest_block": fee_history['oldestBlock'],
                    "base_fee_per_gas": [str(fee) for fee in fee_history.get('baseFeePerGas', [])],
                    "gas_used_ratio": fee_history.get('gasUsedRatio', []),
                    "reward": [[str(r) for r in rewards] for rewards in fee_history.get('reward', [])]
                }
            except Exception as e:
                return {"error": f"Failed to get fee history: {str(e)}"}
        
        result = get_fee_history(block_count, rpc_url)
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
  Calculate total transaction cost in Wei.
  
  ## Parameters
  - gas_limit: Gas limit for transaction
  - gas_price: Gas price in Wei (for legacy transactions)
  - max_fee_per_gas: Max fee per gas (for EIP-1559 transactions)
  
  ## Examples
  
      iex> Lux.Web3.Gas.calculate_cost(21000, "20000000000")
      420000000000000
  """
  def calculate_cost(gas_limit, gas_price) when is_integer(gas_limit) and is_binary(gas_price) do
    gas_price_int = String.to_integer(gas_price)
    gas_limit * gas_price_int
  end

  def calculate_cost(gas_limit, gas_price) when is_integer(gas_limit) and is_integer(gas_price) do
    gas_limit * gas_price
  end

  @doc """
  Convert Wei to Gwei.
  
  ## Examples
  
      iex> Lux.Web3.Gas.wei_to_gwei("20000000000")
      20.0
  """
  def wei_to_gwei(wei) when is_binary(wei) do
    wei
    |> String.to_integer()
    |> wei_to_gwei()
  end

  def wei_to_gwei(wei) when is_integer(wei) do
    wei / 1_000_000_000
  end

  @doc """
  Convert Gwei to Wei.
  
  ## Examples
  
      iex> Lux.Web3.Gas.gwei_to_wei(20)
      "20000000000"
  """
  def gwei_to_wei(gwei) when is_number(gwei) do
    (gwei * 1_000_000_000)
    |> trunc()
    |> Integer.to_string()
  end
end
