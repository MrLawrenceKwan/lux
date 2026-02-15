defmodule Lux.Prisms.SendTransactionPrism do
  @moduledoc """
  A prism that builds, signs, and broadcasts Ethereum transactions.

  ## Examples

      iex> Lux.Prisms.SendTransactionPrism.run(%{
      ...>   from: "0x...",
      ...>   to: "0x...",
      ...>   value: "1000000000000000000",
      ...>   private_key: "0x...",
      ...>   chain: "ethereum",
      ...>   transaction_type: "eip1559"
      ...> })
      {:ok, %{
        transaction_hash: "0x...",
        status: "broadcasted",
        chain: "ethereum",
        explorer_url: "https://etherscan.io/tx/0x..."
      }}

      iex> Lux.Prisms.SendTransactionPrism.run(%{
      ...>   from: "0x...",
      ...>   to: "0x...",
      ...>   value: "1000000000000000000",
      ...>   private_key: "0x...",
      ...>   chain: "polygon",
      ...>   transaction_type: "legacy",
      ...>   wait_for_confirmation: true
      ...> })
      {:ok, %{
        transaction_hash: "0x...",
        status: "confirmed",
        block_number: 12345678,
        gas_used: 21000
      }}
  """

  use Lux.Prism,
    name: "Send Transaction",
    description: "Builds, signs, and broadcasts Ethereum transactions (legacy or EIP-1559)",
    input_schema: %{
      type: :object,
      properties: %{
        from: %{
          type: :string,
          description: "Sender address"
        },
        to: %{
          type: :string,
          description: "Recipient address"
        },
        value: %{
          type: :string,
          description: "Amount in Wei (default: 0)",
          default: "0"
        },
        data: %{
          type: :string,
          description: "Transaction data (default: 0x)",
          default: "0x"
        },
        private_key: %{
          type: :string,
          description: "Private key for signing the transaction"
        },
        chain: %{
          type: :string,
          description: "Chain to send transaction on (default: ethereum)",
          default: "ethereum"
        },
        transaction_type: %{
          type: :string,
          enum: ["legacy", "eip1559"],
          description: "Transaction type (default: eip1559)",
          default: "eip1559"
        },
        gas_limit: %{
          type: :integer,
          description: "Gas limit (optional, will estimate if not provided)"
        },
        gas_price: %{
          type: :string,
          description: "Gas price in Wei (for legacy transactions, optional)"
        },
        max_fee_per_gas: %{
          type: :string,
          description: "Max fee per gas (for EIP-1559 transactions, optional)"
        },
        max_priority_fee_per_gas: %{
          type: :string,
          description: "Max priority fee per gas (for EIP-1559 transactions, optional)"
        },
        nonce: %{
          type: :integer,
          description: "Transaction nonce (optional, will fetch if not provided)"
        },
        wait_for_confirmation: %{
          type: :boolean,
          description: "Wait for transaction confirmation (default: false)",
          default: false
        },
        confirmation_timeout: %{
          type: :integer,
          description: "Confirmation timeout in seconds (default: 300)",
          default: 300
        }
      },
      required: ["from", "to", "private_key"]
    },
    output_schema: %{
      type: :object,
      properties: %{
        transaction_hash: %{
          type: :string,
          description: "Transaction hash"
        },
        status: %{
          type: :string,
          description: "Transaction status (broadcasted or confirmed)"
        },
        block_number: %{
          type: :integer,
          description: "Block number (if confirmed)"
        },
        gas_used: %{
          type: :integer,
          description: "Gas used (if confirmed)"
        },
        chain: %{
          type: :string,
          description: "Chain the transaction was sent on"
        },
        explorer_url: %{
          type: :string,
          description: "Block explorer URL for the transaction"
        }
      },
      required: ["transaction_hash", "status"]
    }

  alias Lux.Web3.{Transaction, Chain}

  require Logger

  def handler(input, _ctx) do
    transaction_type = Map.get(input, :transaction_type, "eip1559")
    chain = Map.get(input, :chain, "ethereum")
    wait_for_confirmation = Map.get(input, :wait_for_confirmation, false)
    confirmation_timeout = Map.get(input, :confirmation_timeout, 300)

    Logger.info("Building #{transaction_type} transaction on #{chain}")

    with {:ok, chain_config} <- Chain.get(chain),
         {:ok, signed_tx} <- build_transaction(input, transaction_type),
         {:ok, broadcast_result} <- Transaction.broadcast(signed_tx["signed_transaction"], chain) do
      tx_hash = broadcast_result["transaction_hash"]
      Logger.info("Transaction broadcasted: #{tx_hash}")

      result = %{
        transaction_hash: tx_hash,
        status: "broadcasted",
        chain: chain,
        explorer_url: "#{chain_config.explorer_url}/tx/#{tx_hash}"
      }

      if wait_for_confirmation do
        Logger.info("Waiting for transaction confirmation...")

        case Transaction.wait_for_confirmation(tx_hash, chain, confirmation_timeout) do
          {:ok, confirmation} ->
            Logger.info("Transaction confirmed in block #{confirmation["block_number"]}")

            {:ok,
             Map.merge(result, %{
               status: "confirmed",
               block_number: confirmation["block_number"],
               gas_used: confirmation["gas_used"]
             })}

          {:error, reason} ->
            Logger.warning("Confirmation failed: #{reason}")
            {:ok, Map.put(result, :confirmation_error, reason)}
        end
      else
        {:ok, result}
      end
    else
      {:error, reason} ->
        Logger.error("Transaction failed: #{reason}")
        {:error, reason}
    end
  end

  defp build_transaction(input, "legacy") do
    params = %{
      from: input.from,
      to: input.to,
      value: Map.get(input, :value, "0"),
      data: Map.get(input, :data, "0x"),
      private_key: input.private_key,
      chain: Map.get(input, :chain, "ethereum")
    }

    # Add optional parameters if provided
    params =
      params
      |> maybe_add(:gas_limit, input)
      |> maybe_add(:gas_price, input)
      |> maybe_add(:nonce, input)

    Transaction.build_legacy(params)
  end

  defp build_transaction(input, "eip1559") do
    params = %{
      from: input.from,
      to: input.to,
      value: Map.get(input, :value, "0"),
      data: Map.get(input, :data, "0x"),
      private_key: input.private_key,
      chain: Map.get(input, :chain, "ethereum")
    }

    # Add optional parameters if provided
    params =
      params
      |> maybe_add(:gas_limit, input)
      |> maybe_add(:max_fee_per_gas, input)
      |> maybe_add(:max_priority_fee_per_gas, input)
      |> maybe_add(:nonce, input)

    Transaction.build_eip1559(params)
  end

  defp maybe_add(params, key, input) do
    case Map.get(input, key) do
      nil -> params
      value -> Map.put(params, key, value)
    end
  end
end
