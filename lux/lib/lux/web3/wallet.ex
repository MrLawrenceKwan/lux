defmodule Lux.Web3.Wallet do
  @moduledoc """
  Multi-wallet management with HD derivation support.
  
  Provides functionality for:
  - Creating new wallets
  - Importing existing wallets from private keys or mnemonics
  - HD wallet derivation (BIP44)
  - Secure key management
  """

  import Lux.Python
  require Lux.Python

  @type t :: %__MODULE__{
          address: String.t(),
          public_key: String.t(),
          mnemonic: String.t() | nil,
          derivation_path: String.t() | nil
        }

  defstruct [:address, :public_key, :mnemonic, :derivation_path]

  @doc """
  Create a new wallet with a randomly generated private key.
  
  ## Examples
  
      iex> Lux.Web3.Wallet.create()
      {:ok, %{
        address: "0x...",
        private_key: "0x...",
        public_key: "0x...",
        mnemonic: "word1 word2 ..."
      }}
  """
  def create do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, %{"success" => true}} <- Lux.Python.import_package("eth_account"),
         {:ok, result} <- create_wallet_internal() do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import required packages: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_wallet_internal do
    result =
      python do
        ~PY"""
        from web3 import Web3
        from eth_account import Account
        import secrets
        
        def create_wallet():
            try:
                # Enable mnemonic features
                Account.enable_unaudited_hdwallet_features()
                
                # Create account with mnemonic
                account, mnemonic = Account.create_with_mnemonic()
                
                return {
                    "address": account.address,
                    "private_key": account.key.hex(),
                    "public_key": Web3.to_hex(account._key_obj.public_key.to_bytes()),
                    "mnemonic": mnemonic
                }
            except Exception as e:
                return {"error": f"Failed to create wallet: {str(e)}"}
        
        result = create_wallet()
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
  Import wallet from private key.
  
  ## Parameters
  - private_key: Hex-encoded private key (with or without 0x prefix)
  
  ## Examples
  
      iex> Lux.Web3.Wallet.from_private_key("0x...")
      {:ok, %{address: "0x...", public_key: "0x..."}}
  """
  def from_private_key(private_key) do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, %{"success" => true}} <- Lux.Python.import_package("eth_account"),
         {:ok, result} <- import_from_private_key(private_key) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import required packages: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp import_from_private_key(private_key) do
    result =
      python variables: %{private_key: private_key} do
        ~PY"""
        from web3 import Web3
        from eth_account import Account
        
        def import_wallet(private_key):
            try:
                # Remove 0x prefix if present
                if private_key.startswith('0x'):
                    private_key = private_key[2:]
                
                account = Account.from_key(private_key)
                
                return {
                    "address": account.address,
                    "public_key": Web3.to_hex(account._key_obj.public_key.to_bytes())
                }
            except Exception as e:
                return {"error": f"Failed to import wallet: {str(e)}"}
        
        result = import_wallet(private_key)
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
  Import wallet from mnemonic phrase.
  
  ## Parameters
  - mnemonic: 12 or 24 word mnemonic phrase
  - derivation_path: Optional BIP44 derivation path (default: "m/44'/60'/0'/0/0")
  
  ## Examples
  
      iex> Lux.Web3.Wallet.from_mnemonic("word1 word2 ... word12")
      {:ok, %{address: "0x...", public_key: "0x...", derivation_path: "m/44'/60'/0'/0/0"}}
  """
  def from_mnemonic(mnemonic, derivation_path \\ "m/44'/60'/0'/0/0") do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, %{"success" => true}} <- Lux.Python.import_package("eth_account"),
         {:ok, result} <- import_from_mnemonic(mnemonic, derivation_path) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import required packages: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp import_from_mnemonic(mnemonic, derivation_path) do
    result =
      python variables: %{mnemonic: mnemonic, derivation_path: derivation_path} do
        ~PY"""
        from web3 import Web3
        from eth_account import Account
        
        def import_from_mnemonic(mnemonic, derivation_path):
            try:
                # Enable mnemonic features
                Account.enable_unaudited_hdwallet_features()
                
                # Derive account from mnemonic
                account = Account.from_mnemonic(mnemonic, account_path=derivation_path)
                
                return {
                    "address": account.address,
                    "public_key": Web3.to_hex(account._key_obj.public_key.to_bytes()),
                    "derivation_path": derivation_path
                }
            except Exception as e:
                return {"error": f"Failed to import from mnemonic: {str(e)}"}
        
        result = import_from_mnemonic(mnemonic, derivation_path)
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
  Derive multiple accounts from a mnemonic using HD wallet derivation.
  
  ## Parameters
  - mnemonic: 12 or 24 word mnemonic phrase
  - count: Number of accounts to derive (default: 5)
  - start_index: Starting index for derivation (default: 0)
  
  ## Examples
  
      iex> Lux.Web3.Wallet.derive_accounts("word1 word2 ...", 3)
      {:ok, [
        %{address: "0x...", derivation_path: "m/44'/60'/0'/0/0"},
        %{address: "0x...", derivation_path: "m/44'/60'/0'/0/1"},
        %{address: "0x...", derivation_path: "m/44'/60'/0'/0/2"}
      ]}
  """
  def derive_accounts(mnemonic, count \\ 5, start_index \\ 0) do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, %{"success" => true}} <- Lux.Python.import_package("eth_account"),
         {:ok, result} <- derive_accounts_internal(mnemonic, count, start_index) do
      {:ok, result}
    else
      {:ok, %{"success" => false, "error" => error}} ->
        {:error, "Failed to import required packages: #{error}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp derive_accounts_internal(mnemonic, count, start_index) do
    result =
      python variables: %{mnemonic: mnemonic, count: count, start_index: start_index} do
        ~PY"""
        from web3 import Web3
        from eth_account import Account
        
        def derive_accounts(mnemonic, count, start_index):
            try:
                # Enable mnemonic features
                Account.enable_unaudited_hdwallet_features()
                
                accounts = []
                for i in range(start_index, start_index + count):
                    derivation_path = f"m/44'/60'/0'/0/{i}"
                    account = Account.from_mnemonic(mnemonic, account_path=derivation_path)
                    
                    accounts.append({
                        "address": account.address,
                        "public_key": Web3.to_hex(account._key_obj.public_key.to_bytes()),
                        "derivation_path": derivation_path,
                        "index": i
                    })
                
                return accounts
            except Exception as e:
                return {"error": f"Failed to derive accounts: {str(e)}"}
        
        result = derive_accounts(mnemonic, count, start_index)
        result
        """
      end

    if is_map(result) and Map.has_key?(result, "error") do
      {:error, result["error"]}
    else
      {:ok, result}
    end
  end

  @doc """
  Validate an Ethereum address.
  
  ## Examples
  
      iex> Lux.Web3.Wallet.valid_address?("0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb")
      true
  """
  def valid_address?(address) do
    with {:ok, %{"success" => true}} <- Lux.Python.import_package("web3"),
         {:ok, result} <- validate_address(address) do
      result
    else
      _ -> false
    end
  end

  defp validate_address(address) do
    result =
      python variables: %{address: address} do
        ~PY"""
        from web3 import Web3
        
        def validate_address(address):
            try:
                return Web3.is_address(address)
            except Exception as e:
                return False
        
        result = validate_address(address)
        result
        """
      end

    {:ok, result}
  end
end
