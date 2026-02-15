defmodule Lux.Web3.Chain do
  @moduledoc """
  Multi-chain EVM configuration and management.
  
  Provides chain configurations for multiple EVM-compatible networks including
  RPC endpoints, chain IDs, and network-specific parameters.
  """

  @type t :: %__MODULE__{
          name: String.t(),
          chain_id: non_neg_integer(),
          rpc_url: String.t(),
          explorer_url: String.t(),
          native_currency: map()
        }

  defstruct [:name, :chain_id, :rpc_url, :explorer_url, :native_currency]

  @supported_chains %{
    "ethereum" => %{
      name: "Ethereum Mainnet",
      chain_id: 1,
      rpc_url_template: "https://eth-mainnet.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://etherscan.io",
      native_currency: %{name: "Ether", symbol: "ETH", decimals: 18}
    },
    "sepolia" => %{
      name: "Sepolia Testnet",
      chain_id: 11_155_111,
      rpc_url_template: "https://eth-sepolia.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://sepolia.etherscan.io",
      native_currency: %{name: "Sepolia Ether", symbol: "ETH", decimals: 18}
    },
    "goerli" => %{
      name: "Goerli Testnet",
      chain_id: 5,
      rpc_url_template: "https://eth-goerli.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://goerli.etherscan.io",
      native_currency: %{name: "Goerli Ether", symbol: "ETH", decimals: 18}
    },
    "polygon" => %{
      name: "Polygon Mainnet",
      chain_id: 137,
      rpc_url_template: "https://polygon-mainnet.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://polygonscan.com",
      native_currency: %{name: "MATIC", symbol: "MATIC", decimals: 18}
    },
    "polygon_mumbai" => %{
      name: "Polygon Mumbai",
      chain_id: 80_001,
      rpc_url_template: "https://polygon-mumbai.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://mumbai.polygonscan.com",
      native_currency: %{name: "MATIC", symbol: "MATIC", decimals: 18}
    },
    "arbitrum" => %{
      name: "Arbitrum One",
      chain_id: 42_161,
      rpc_url_template: "https://arb-mainnet.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://arbiscan.io",
      native_currency: %{name: "Ether", symbol: "ETH", decimals: 18}
    },
    "optimism" => %{
      name: "Optimism",
      chain_id: 10,
      rpc_url_template: "https://opt-mainnet.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://optimistic.etherscan.io",
      native_currency: %{name: "Ether", symbol: "ETH", decimals: 18}
    },
    "base" => %{
      name: "Base",
      chain_id: 8453,
      rpc_url_template: "https://base-mainnet.g.alchemy.com/v2/{api_key}",
      explorer_url: "https://basescan.org",
      native_currency: %{name: "Ether", symbol: "ETH", decimals: 18}
    }
  }

  @doc """
  Get configuration for a specific chain.
  
  ## Parameters
  - chain_name: Chain identifier (e.g., "ethereum", "polygon")
  - api_key: Optional API key for RPC provider
  
  ## Examples
  
      iex> Lux.Web3.Chain.get("ethereum", "your_api_key")
      {:ok, %Lux.Web3.Chain{name: "Ethereum Mainnet", chain_id: 1, ...}}
      
      iex> Lux.Web3.Chain.get("unknown")
      {:error, "Chain not supported: unknown"}
  """
  def get(chain_name, api_key \\ nil) do
    api_key = api_key || Lux.Config.alchemy_api_key()

    case Map.get(@supported_chains, chain_name) do
      nil ->
        {:error, "Chain not supported: #{chain_name}"}

      config ->
        rpc_url = String.replace(config.rpc_url_template, "{api_key}", api_key)

        chain = %__MODULE__{
          name: config.name,
          chain_id: config.chain_id,
          rpc_url: rpc_url,
          explorer_url: config.explorer_url,
          native_currency: config.native_currency
        }

        {:ok, chain}
    end
  end

  @doc """
  List all supported chain names.
  
  ## Examples
  
      iex> Lux.Web3.Chain.list_supported()
      ["ethereum", "sepolia", "goerli", "polygon", ...]
  """
  def list_supported do
    Map.keys(@supported_chains)
  end

  @doc """
  Get chain by chain ID.
  
  ## Examples
  
      iex> Lux.Web3.Chain.get_by_chain_id(1, "api_key")
      {:ok, %Lux.Web3.Chain{name: "Ethereum Mainnet", ...}}
  """
  def get_by_chain_id(chain_id, api_key \\ nil) do
    @supported_chains
    |> Enum.find(fn {_key, config} -> config.chain_id == chain_id end)
    |> case do
      {chain_name, _config} -> get(chain_name, api_key)
      nil -> {:error, "Chain ID not found: #{chain_id}"}
    end
  end

  @doc """
  Validate if a chain is supported.
  
  ## Examples
  
      iex> Lux.Web3.Chain.supported?("ethereum")
      true
      
      iex> Lux.Web3.Chain.supported?("unknown")
      false
  """
  def supported?(chain_name) do
    Map.has_key?(@supported_chains, chain_name)
  end
end
