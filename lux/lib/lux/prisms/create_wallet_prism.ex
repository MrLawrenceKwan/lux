defmodule Lux.Prisms.CreateWalletPrism do
  @moduledoc """
  A prism that creates or imports Ethereum wallets.

  ## Examples

      iex> Lux.Prisms.CreateWalletPrism.run(%{action: "create"})
      {:ok, %{
        address: "0x...",
        public_key: "0x...",
        mnemonic: "word1 word2 ...",
        message: "Wallet created successfully. IMPORTANT: Save your mnemonic phrase securely!"
      }}

      iex> Lux.Prisms.CreateWalletPrism.run(%{
      ...>   action: "import_mnemonic",
      ...>   mnemonic: "word1 word2 ... word12"
      ...> })
      {:ok, %{
        address: "0x...",
        derivation_path: "m/44'/60'/0'/0/0"
      }}

      iex> Lux.Prisms.CreateWalletPrism.run(%{
      ...>   action: "derive",
      ...>   mnemonic: "word1 word2 ...",
      ...>   count: 3
      ...> })
      {:ok, %{
        accounts: [
          %{address: "0x...", derivation_path: "m/44'/60'/0'/0/0", index: 0},
          %{address: "0x...", derivation_path: "m/44'/60'/0'/0/1", index: 1},
          %{address: "0x...", derivation_path: "m/44'/60'/0'/0/2", index: 2}
        ]
      }}
  """

  use Lux.Prism,
    name: "Create/Import Wallet",
    description:
      "Creates a new Ethereum wallet or imports an existing wallet from private key or mnemonic",
    input_schema: %{
      type: :object,
      properties: %{
        action: %{
          type: :string,
          enum: ["create", "import_private_key", "import_mnemonic", "derive"],
          description:
            "Action to perform: 'create' for new wallet, 'import_private_key' to import from private key, 'import_mnemonic' to import from mnemonic, 'derive' to derive multiple accounts from mnemonic"
        },
        private_key: %{
          type: :string,
          description: "Private key (required for 'import_private_key' action)"
        },
        mnemonic: %{
          type: :string,
          description: "Mnemonic phrase (required for 'import_mnemonic' and 'derive' actions)"
        },
        derivation_path: %{
          type: :string,
          description:
            "BIP44 derivation path (optional, default: m/44'/60'/0'/0/0) for 'import_mnemonic' action",
          default: "m/44'/60'/0'/0/0"
        },
        count: %{
          type: :integer,
          description: "Number of accounts to derive (for 'derive' action, default: 5)",
          default: 5
        },
        start_index: %{
          type: :integer,
          description: "Starting index for derivation (for 'derive' action, default: 0)",
          default: 0
        }
      },
      required: ["action"]
    },
    output_schema: %{
      type: :object,
      properties: %{
        address: %{
          type: :string,
          description: "Wallet address"
        },
        public_key: %{
          type: :string,
          description: "Public key"
        },
        private_key: %{
          type: :string,
          description: "Private key (only for 'create' action, never logged)"
        },
        mnemonic: %{
          type: :string,
          description: "Mnemonic phrase (only for 'create' action)"
        },
        derivation_path: %{
          type: :string,
          description: "Derivation path used"
        },
        accounts: %{
          type: :array,
          description: "List of derived accounts (for 'derive' action)"
        },
        message: %{
          type: :string,
          description: "Status message"
        }
      }
    }

  alias Lux.Web3.Wallet

  require Logger

  def handler(%{action: "create"}, _ctx) do
    case Wallet.create() do
      {:ok, result} ->
        Logger.info("New wallet created: #{result["address"]}")

        {:ok,
         %{
           address: result["address"],
           public_key: result["public_key"],
           private_key: result["private_key"],
           mnemonic: result["mnemonic"],
           message:
             "Wallet created successfully. IMPORTANT: Save your mnemonic phrase and private key securely!"
         }}

      {:error, reason} ->
        Logger.error("Failed to create wallet: #{reason}")
        {:error, reason}
    end
  end

  def handler(%{action: "import_private_key", private_key: private_key}, _ctx) do
    case Wallet.from_private_key(private_key) do
      {:ok, result} ->
        Logger.info("Wallet imported from private key: #{result["address"]}")

        {:ok,
         %{
           address: result["address"],
           public_key: result["public_key"],
           message: "Wallet imported successfully from private key"
         }}

      {:error, reason} ->
        Logger.error("Failed to import wallet from private key: #{reason}")
        {:error, reason}
    end
  end

  def handler(%{action: "import_private_key"}, _ctx) do
    {:error, "Missing required parameter: private_key"}
  end

  def handler(%{action: "import_mnemonic", mnemonic: mnemonic} = input, _ctx) do
    derivation_path = Map.get(input, :derivation_path, "m/44'/60'/0'/0/0")

    case Wallet.from_mnemonic(mnemonic, derivation_path) do
      {:ok, result} ->
        Logger.info("Wallet imported from mnemonic: #{result["address"]}")

        {:ok,
         %{
           address: result["address"],
           public_key: result["public_key"],
           derivation_path: result["derivation_path"],
           message: "Wallet imported successfully from mnemonic"
         }}

      {:error, reason} ->
        Logger.error("Failed to import wallet from mnemonic: #{reason}")
        {:error, reason}
    end
  end

  def handler(%{action: "import_mnemonic"}, _ctx) do
    {:error, "Missing required parameter: mnemonic"}
  end

  def handler(%{action: "derive", mnemonic: mnemonic} = input, _ctx) do
    count = Map.get(input, :count, 5)
    start_index = Map.get(input, :start_index, 0)

    case Wallet.derive_accounts(mnemonic, count, start_index) do
      {:ok, accounts} ->
        Logger.info("Derived #{length(accounts)} accounts from mnemonic")

        {:ok,
         %{
           accounts: accounts,
           count: length(accounts),
           message: "Successfully derived #{length(accounts)} accounts"
         }}

      {:error, reason} ->
        Logger.error("Failed to derive accounts: #{reason}")
        {:error, reason}
    end
  end

  def handler(%{action: "derive"}, _ctx) do
    {:error, "Missing required parameter: mnemonic"}
  end

  def handler(%{action: action}, _ctx) do
    {:error, "Invalid action: #{action}. Must be one of: create, import_private_key, import_mnemonic, derive"}
  end

  def handler(_input, _ctx) do
    {:error, "Missing required parameter: action"}
  end
end
