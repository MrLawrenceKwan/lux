defmodule Lux.Web3.ChainTest do
  use ExUnit.Case, async: true
  doctest Lux.Web3.Chain

  alias Lux.Web3.Chain

  describe "get/2" do
    test "returns ethereum mainnet configuration" do
      {:ok, chain} = Chain.get("ethereum", "test_api_key")

      assert chain.name == "Ethereum Mainnet"
      assert chain.chain_id == 1
      assert String.contains?(chain.rpc_url, "test_api_key")
      assert chain.explorer_url == "https://etherscan.io"
      assert chain.native_currency.symbol == "ETH"
    end

    test "returns polygon configuration" do
      {:ok, chain} = Chain.get("polygon", "test_api_key")

      assert chain.name == "Polygon Mainnet"
      assert chain.chain_id == 137
      assert chain.native_currency.symbol == "MATIC"
    end

    test "returns error for unsupported chain" do
      {:error, message} = Chain.get("unsupported_chain")

      assert message == "Chain not supported: unsupported_chain"
    end
  end

  describe "list_supported/0" do
    test "returns list of supported chains" do
      chains = Chain.list_supported()

      assert is_list(chains)
      assert "ethereum" in chains
      assert "polygon" in chains
      assert "arbitrum" in chains
      assert "optimism" in chains
      assert "base" in chains
    end
  end

  describe "get_by_chain_id/2" do
    test "returns chain by chain ID" do
      {:ok, chain} = Chain.get_by_chain_id(1, "test_api_key")

      assert chain.name == "Ethereum Mainnet"
      assert chain.chain_id == 1
    end

    test "returns polygon by chain ID" do
      {:ok, chain} = Chain.get_by_chain_id(137, "test_api_key")

      assert chain.name == "Polygon Mainnet"
      assert chain.chain_id == 137
    end

    test "returns error for unknown chain ID" do
      {:error, message} = Chain.get_by_chain_id(99999)

      assert message == "Chain ID not found: 99999"
    end
  end

  describe "supported?/1" do
    test "returns true for supported chains" do
      assert Chain.supported?("ethereum") == true
      assert Chain.supported?("polygon") == true
      assert Chain.supported?("arbitrum") == true
    end

    test "returns false for unsupported chains" do
      assert Chain.supported?("unknown") == false
      assert Chain.supported?("fake_chain") == false
    end
  end
end
