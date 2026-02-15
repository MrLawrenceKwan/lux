defmodule Lux.Web3.WalletTest do
  use ExUnit.Case, async: false
  doctest Lux.Web3.Wallet

  alias Lux.Web3.Wallet

  @moduletag :integration

  describe "create/0" do
    test "creates a new wallet with mnemonic" do
      {:ok, result} = Wallet.create()

      assert is_binary(result["address"])
      assert String.starts_with?(result["address"], "0x")
      assert String.length(result["address"]) == 42

      assert is_binary(result["private_key"])
      assert String.starts_with?(result["private_key"], "0x")

      assert is_binary(result["public_key"])
      assert String.starts_with?(result["public_key"], "0x")

      assert is_binary(result["mnemonic"])
      # Mnemonic should have 12 or 24 words
      word_count = result["mnemonic"] |> String.split(" ") |> length()
      assert word_count in [12, 24]
    end
  end

  describe "from_private_key/1" do
    test "imports wallet from valid private key" do
      # Create a wallet first to get a valid private key
      {:ok, created} = Wallet.create()
      private_key = created["private_key"]

      {:ok, result} = Wallet.from_private_key(private_key)

      assert result["address"] == created["address"]
      assert is_binary(result["public_key"])
    end

    test "imports wallet from private key without 0x prefix" do
      {:ok, created} = Wallet.create()
      private_key = String.replace_prefix(created["private_key"], "0x", "")

      {:ok, result} = Wallet.from_private_key(private_key)

      assert result["address"] == created["address"]
    end

    test "returns error for invalid private key" do
      {:error, _reason} = Wallet.from_private_key("invalid_key")
    end
  end

  describe "from_mnemonic/2" do
    test "imports wallet from mnemonic" do
      {:ok, created} = Wallet.create()
      mnemonic = created["mnemonic"]

      {:ok, result} = Wallet.from_mnemonic(mnemonic)

      assert result["address"] == created["address"]
      assert result["derivation_path"] == "m/44'/60'/0'/0/0"
    end

    test "imports wallet with custom derivation path" do
      {:ok, created} = Wallet.create()
      mnemonic = created["mnemonic"]
      custom_path = "m/44'/60'/0'/0/1"

      {:ok, result} = Wallet.from_mnemonic(mnemonic, custom_path)

      assert result["derivation_path"] == custom_path
      assert is_binary(result["address"])
      # Different derivation path should give different address
      assert result["address"] != created["address"]
    end

    test "returns error for invalid mnemonic" do
      {:error, _reason} = Wallet.from_mnemonic("invalid mnemonic phrase")
    end
  end

  describe "derive_accounts/3" do
    test "derives multiple accounts from mnemonic" do
      {:ok, created} = Wallet.create()
      mnemonic = created["mnemonic"]

      {:ok, accounts} = Wallet.derive_accounts(mnemonic, 3)

      assert length(accounts) == 3

      # Check first account matches the original
      assert Enum.at(accounts, 0)["address"] == created["address"]
      assert Enum.at(accounts, 0)["derivation_path"] == "m/44'/60'/0'/0/0"
      assert Enum.at(accounts, 0)["index"] == 0

      # Check accounts have different addresses
      addresses = Enum.map(accounts, & &1["address"])
      assert length(Enum.uniq(addresses)) == 3

      # Check derivation paths increment
      Enum.with_index(accounts, fn account, i ->
        assert account["derivation_path"] == "m/44'/60'/0'/0/#{i}"
        assert account["index"] == i
      end)
    end

    test "derives accounts with custom start index" do
      {:ok, created} = Wallet.create()
      mnemonic = created["mnemonic"]

      {:ok, accounts} = Wallet.derive_accounts(mnemonic, 2, 5)

      assert length(accounts) == 2
      assert Enum.at(accounts, 0)["index"] == 5
      assert Enum.at(accounts, 1)["index"] == 6
      assert Enum.at(accounts, 0)["derivation_path"] == "m/44'/60'/0'/0/5"
    end
  end

  describe "valid_address?/1" do
    test "returns true for valid Ethereum address" do
      {:ok, wallet} = Wallet.create()

      assert Wallet.valid_address?(wallet["address"]) == true
    end

    test "returns true for checksummed address" do
      # Known valid Ethereum address
      assert Wallet.valid_address?("0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb") == true
    end

    test "returns true for lowercase address" do
      assert Wallet.valid_address?("0x742d35cc6634c0532925a3b844bc9e7595f0beb") == true
    end

    test "returns false for invalid address" do
      assert Wallet.valid_address?("invalid") == false
      assert Wallet.valid_address?("0xinvalid") == false
      assert Wallet.valid_address?("0x123") == false
    end
  end
end
