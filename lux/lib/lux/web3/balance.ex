defmodule Lux.Web3.Balance do
  @moduledoc """
  Multi-chain balance monitoring and tracking.
  
  Provides functionality for:
  - Checking native token balances across multiple chains
  - Checking ERC-20 token balances
  - Batch balance queries
  - Balance change monitoring
  """

  import Lux.Python
  require Lux.Python

  alias Lux.Web3.Chain

  @doc """
  Get native token balance for an address on a specific chain.
  
  ## Parameters
  - address: Wallet address
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Balance.get_balance("0x...", "ethereum")
      {:ok, %{
        balance_wei: "1500000000000000000",
        balance_eth: 1.5,
        chain: "ethereum"
      }}
  """
  def get_balance(address, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_balance_internal(address, chain_config) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_balance_internal(address, chain_config) do
    result =
      python variables: %{
               address: address,
               rpc_url: chain_config.rpc_url,
               chain: chain_config.name,
               symbol: chain_config.native_currency.symbol
             } do
        ~PY"""
        from web3 import Web3
        
        def get_balance(address, rpc_url, chain, symbol):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                # Convert to checksum address
                checksum_address = w3.to_checksum_address(address)
                
                # Get balance in Wei
                balance_wei = w3.eth.get_balance(checksum_address)
                
                # Convert to main unit (ETH, MATIC, etc.)
                balance_main = Web3.from_wei(balance_wei, 'ether')
                
                return {
                    "balance_wei": str(balance_wei),
                    "balance": float(balance_main),
                    "chain": chain,
                    "symbol": symbol,
                    "address": checksum_address
                }
            except Exception as e:
                return {"error": f"Failed to get balance: {str(e)}"}
        
        result = get_balance(address, rpc_url, chain, symbol)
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
  Get balances across multiple chains for an address.
  
  ## Parameters
  - address: Wallet address
  - chains: List of chain names (default: ["ethereum", "polygon", "arbitrum"])
  
  ## Examples
  
      iex> Lux.Web3.Balance.get_multi_chain_balance("0x...")
      {:ok, [
        %{chain: "ethereum", balance: 1.5, symbol: "ETH"},
        %{chain: "polygon", balance: 100.0, symbol: "MATIC"}
      ]}
  """
  def get_multi_chain_balance(address, chains \\ ["ethereum", "polygon", "arbitrum"]) do
    results =
      chains
      |> Enum.map(fn chain ->
        case get_balance(address, chain) do
          {:ok, balance} -> balance
          {:error, _} -> nil
        end
      end)
      |> Enum.filter(&(&1 != nil))

    {:ok, results}
  end

  @doc """
  Get ERC-20 token balance for an address.
  
  ## Parameters
  - address: Wallet address
  - token_address: ERC-20 token contract address
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Balance.get_token_balance("0x...", "0xdac17f958d2ee523a2206206994597c13d831ec7")
      {:ok, %{
        balance: "1000000000",
        decimals: 6,
        symbol: "USDT",
        formatted_balance: 1000.0
      }}
  """
  def get_token_balance(address, token_address, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_token_balance_internal(address, token_address, chain_config) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_token_balance_internal(address, token_address, chain_config) do
    result =
      python variables: %{
               address: address,
               token_address: token_address,
               rpc_url: chain_config.rpc_url
             } do
        ~PY"""
        from web3 import Web3
        
        # ERC-20 ABI (minimal for balance, decimals, symbol)
        ERC20_ABI = [
            {
                "constant": True,
                "inputs": [{"name": "_owner", "type": "address"}],
                "name": "balanceOf",
                "outputs": [{"name": "balance", "type": "uint256"}],
                "type": "function"
            },
            {
                "constant": True,
                "inputs": [],
                "name": "decimals",
                "outputs": [{"name": "", "type": "uint8"}],
                "type": "function"
            },
            {
                "constant": True,
                "inputs": [],
                "name": "symbol",
                "outputs": [{"name": "", "type": "string"}],
                "type": "function"
            }
        ]
        
        def get_token_balance(address, token_address, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                # Convert to checksum addresses
                checksum_address = w3.to_checksum_address(address)
                checksum_token = w3.to_checksum_address(token_address)
                
                # Create contract instance
                contract = w3.eth.contract(address=checksum_token, abi=ERC20_ABI)
                
                # Get balance
                balance = contract.functions.balanceOf(checksum_address).call()
                
                # Get decimals and symbol
                try:
                    decimals = contract.functions.decimals().call()
                    symbol = contract.functions.symbol().call()
                except:
                    decimals = 18
                    symbol = "Unknown"
                
                # Format balance
                formatted_balance = balance / (10 ** decimals)
                
                return {
                    "balance": str(balance),
                    "decimals": decimals,
                    "symbol": symbol,
                    "formatted_balance": float(formatted_balance),
                    "token_address": checksum_token,
                    "address": checksum_address
                }
            except Exception as e:
                return {"error": f"Failed to get token balance: {str(e)}"}
        
        result = get_token_balance(address, token_address, rpc_url)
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
  Get balances for multiple tokens on a single chain.
  
  ## Parameters
  - address: Wallet address
  - token_addresses: List of ERC-20 token contract addresses
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Balance.get_multi_token_balance("0x...", ["0x...", "0x..."])
      {:ok, [
        %{symbol: "USDT", formatted_balance: 1000.0},
        %{symbol: "USDC", formatted_balance: 500.0}
      ]}
  """
  def get_multi_token_balance(address, token_addresses, chain \\ "ethereum") do
    results =
      token_addresses
      |> Enum.map(fn token_address ->
        case get_token_balance(address, token_address, chain) do
          {:ok, balance} -> balance
          {:error, _} -> nil
        end
      end)
      |> Enum.filter(&(&1 != nil))

    {:ok, results}
  end

  @doc """
  Get transaction count (nonce) for an address.
  
  ## Parameters
  - address: Wallet address
  - chain: Chain name (default: "ethereum")
  
  ## Examples
  
      iex> Lux.Web3.Balance.get_transaction_count("0x...")
      {:ok, %{transaction_count: 42}}
  """
  def get_transaction_count(address, chain \\ "ethereum") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, chain_config} <- Chain.get(chain),
         {:ok, result} <- get_transaction_count_internal(address, chain_config.rpc_url) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import web3: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_transaction_count_internal(address, rpc_url) do
    result =
      python variables: %{address: address, rpc_url: rpc_url} do
        ~PY"""
        from web3 import Web3
        
        def get_transaction_count(address, rpc_url):
            try:
                w3 = Web3(Web3.HTTPProvider(rpc_url))
                
                checksum_address = w3.to_checksum_address(address)
                nonce = w3.eth.get_transaction_count(checksum_address)
                
                return {
                    "transaction_count": nonce,
                    "address": checksum_address
                }
            except Exception as e:
                return {"error": f"Failed to get transaction count: {str(e)}"}
        
        result = get_transaction_count(address, rpc_url)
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
