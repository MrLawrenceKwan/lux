defmodule Lux.Prisms.EstimateGasPrism do
  @moduledoc """
  A prism that estimates gas costs for Ethereum transactions.

  ## Examples

      iex> Lux.Prisms.EstimateGasPrism.run(%{
      ...>   from: "0x...",
      ...>   to: "0x...",
      ...>   value: "1000000000000000000",
      ...>   chain: "ethereum"
      ...> })
      {:ok, %{
        gas_limit: 25200,
        gas_estimate: 21000,
        gas_price_data: %{
          legacy_gas_price: "20000000000",
          max_fee_per_gas: "25000000000",
          max_priority_fee_per_gas: "2000000000"
        },
        estimated_cost_legacy: %{
          wei: "504000000000000",
          eth: 0.000504,
          gwei: 504.0
        },
        estimated_cost_eip1559: %{
          wei: "630000000000000",
          eth: 0.00063,
          gwei: 630.0
        },
        chain: "ethereum"
      }}

      iex> Lux.Prisms.EstimateGasPrism.run(%{
      ...>   action: "get_gas_price",
      ...>   chain: "polygon"
      ...> })
      {:ok, %{
        legacy_gas_price: "30000000000",
        max_fee_per_gas: "35000000000",
        max_priority_fee_per_gas: "30000000000",
        supports_eip1559: true,
        chain: "polygon"
      }}
  """

  use Lux.Prism,
    name: "Estimate Gas",
    description: "Estimates gas costs for Ethereum transactions and provides current gas prices",
    input_schema: %{
      type: :object,
      properties: %{
        action: %{
          type: :string,
          enum: ["estimate_transaction", "get_gas_price", "get_fee_history"],
          description:
            "Action to perform (default: estimate_transaction). 'estimate_transaction' estimates gas for a transaction, 'get_gas_price' gets current gas prices, 'get_fee_history' gets historical fee data",
          default: "estimate_transaction"
        },
        from: %{
          type: :string,
          description: "Sender address (for estimate_transaction)"
        },
        to: %{
          type: :string,
          description: "Recipient address (for estimate_transaction)"
        },
        value: %{
          type: :string,
          description: "Amount in Wei (for estimate_transaction, default: 0)",
          default: "0"
        },
        data: %{
          type: :string,
          description: "Transaction data (for estimate_transaction, default: 0x)",
          default: "0x"
        },
        chain: %{
          type: :string,
          description: "Chain to estimate gas on (default: ethereum)",
          default: "ethereum"
        },
        block_count: %{
          type: :integer,
          description: "Number of blocks to analyze (for get_fee_history, default: 10)",
          default: 10
        }
      }
    },
    output_schema: %{
      type: :object,
      properties: %{
        gas_limit: %{
          type: :integer,
          description: "Recommended gas limit (with 20% buffer)"
        },
        gas_estimate: %{
          type: :integer,
          description: "Raw gas estimate"
        },
        gas_price_data: %{
          type: :object,
          description: "Current gas price information"
        },
        estimated_cost_legacy: %{
          type: :object,
          description: "Estimated cost for legacy transaction"
        },
        estimated_cost_eip1559: %{
          type: :object,
          description: "Estimated cost for EIP-1559 transaction"
        },
        chain: %{
          type: :string,
          description: "Chain used for estimation"
        }
      }
    }

  alias Lux.Web3.Gas

  require Logger

  def handler(%{action: "estimate_transaction"} = input, _ctx) do
    chain = Map.get(input, :chain, "ethereum")

    Logger.info("Estimating gas for transaction on #{chain}")

    with {:ok, gas_estimate} <- Gas.estimate_gas(input),
         {:ok, gas_prices} <- Gas.get_gas_price(chain) do
      gas_limit = gas_estimate["gas_limit"]
      legacy_gas_price = String.to_integer(gas_prices["legacy_gas_price"])

      # Calculate costs
      legacy_cost = gas_limit * legacy_gas_price
      legacy_cost_eth = legacy_cost / 1_000_000_000_000_000_000
      legacy_cost_gwei = Gas.wei_to_gwei(legacy_cost)

      result = %{
        gas_limit: gas_limit,
        gas_estimate: gas_estimate["gas_estimate"],
        gas_price_data: gas_prices,
        estimated_cost_legacy: %{
          wei: Integer.to_string(legacy_cost),
          eth: legacy_cost_eth,
          gwei: legacy_cost_gwei
        },
        chain: chain
      }

      # Add EIP-1559 cost if supported
      result =
        if Map.get(gas_prices, "supports_eip1559") do
          max_fee = String.to_integer(gas_prices["max_fee_per_gas"])
          eip1559_cost = gas_limit * max_fee
          eip1559_cost_eth = eip1559_cost / 1_000_000_000_000_000_000
          eip1559_cost_gwei = Gas.wei_to_gwei(eip1559_cost)

          Map.put(result, :estimated_cost_eip1559, %{
            wei: Integer.to_string(eip1559_cost),
            eth: eip1559_cost_eth,
            gwei: eip1559_cost_gwei
          })
        else
          result
        end

      Logger.info("Gas estimation complete: #{gas_limit} gas limit")
      {:ok, result}
    else
      {:error, reason} ->
        Logger.error("Gas estimation failed: #{reason}")
        {:error, reason}
    end
  end

  def handler(%{action: "get_gas_price"} = input, _ctx) do
    chain = Map.get(input, :chain, "ethereum")

    Logger.info("Getting gas prices for #{chain}")

    case Gas.get_gas_price(chain) do
      {:ok, gas_prices} ->
        result =
          gas_prices
          |> Map.put("chain", chain)
          |> add_gwei_values()

        Logger.info("Gas prices retrieved for #{chain}")
        {:ok, result}

      {:error, reason} ->
        Logger.error("Failed to get gas prices: #{reason}")
        {:error, reason}
    end
  end

  def handler(%{action: "get_fee_history"} = input, _ctx) do
    chain = Map.get(input, :chain, "ethereum")
    block_count = Map.get(input, :block_count, 10)

    Logger.info("Getting fee history for #{chain} (#{block_count} blocks)")

    case Gas.get_fee_history(block_count, chain) do
      {:ok, fee_history} ->
        result =
          fee_history
          |> Map.put("chain", chain)
          |> Map.put("block_count", block_count)

        Logger.info("Fee history retrieved for #{chain}")
        {:ok, result}

      {:error, reason} ->
        Logger.error("Failed to get fee history: #{reason}")
        {:error, reason}
    end
  end

  def handler(input, _ctx) do
    action = Map.get(input, :action, "estimate_transaction")

    case action do
      "estimate_transaction" ->
        if Map.has_key?(input, :from) and Map.has_key?(input, :to) do
          handler(Map.put(input, :action, "estimate_transaction"), nil)
        else
          {:error, "Missing required parameters: from and to"}
        end

      _ ->
        {:error, "Invalid action: #{action}"}
    end
  end

  defp add_gwei_values(gas_prices) do
    gas_prices
    |> maybe_add_gwei("legacy_gas_price", "legacy_gas_price_gwei")
    |> maybe_add_gwei("max_fee_per_gas", "max_fee_per_gas_gwei")
    |> maybe_add_gwei("max_priority_fee_per_gas", "max_priority_fee_per_gas_gwei")
    |> maybe_add_gwei("base_fee_per_gas", "base_fee_per_gas_gwei")
  end

  defp maybe_add_gwei(map, wei_key, gwei_key) do
    case Map.get(map, wei_key) do
      nil ->
        map

      wei_value ->
        gwei_value = Gas.wei_to_gwei(wei_value)
        Map.put(map, gwei_key, gwei_value)
    end
  end
end
