defmodule Lux.Web3.GasTest do
  use ExUnit.Case, async: true
  doctest Lux.Web3.Gas

  alias Lux.Web3.Gas

  describe "calculate_cost/2" do
    test "calculates cost with integer values" do
      cost = Gas.calculate_cost(21_000, 20_000_000_000)

      assert cost == 420_000_000_000_000
    end

    test "calculates cost with string gas price" do
      cost = Gas.calculate_cost(21_000, "20000000000")

      assert cost == 420_000_000_000_000
    end
  end

  describe "wei_to_gwei/1" do
    test "converts wei string to gwei" do
      gwei = Gas.wei_to_gwei("20000000000")

      assert gwei == 20.0
    end

    test "converts wei integer to gwei" do
      gwei = Gas.wei_to_gwei(20_000_000_000)

      assert gwei == 20.0
    end

    test "converts large wei value" do
      gwei = Gas.wei_to_gwei("1000000000000")

      assert gwei == 1000.0
    end
  end

  describe "gwei_to_wei/1" do
    test "converts gwei to wei string" do
      wei = Gas.gwei_to_wei(20)

      assert wei == "20000000000"
    end

    test "converts fractional gwei to wei" do
      wei = Gas.gwei_to_wei(20.5)

      assert wei == "20500000000"
    end

    test "handles large gwei values" do
      wei = Gas.gwei_to_wei(1000)

      assert wei == "1000000000000"
    end
  end

  @moduletag :integration

  describe "estimate_gas/1 (integration)" do
    test "estimates gas for simple transfer" do
      # This test requires a live RPC connection
      # Using a simple transfer which should estimate around 21000 gas
      params = %{
        from: "0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb",
        to: "0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb",
        value: "1000000000000000000",
        chain: "ethereum"
      }

      case Gas.estimate_gas(params) do
        {:ok, result} ->
          assert is_integer(result["gas_limit"])
          assert is_integer(result["gas_estimate"])
          # Gas estimate for simple transfer should be 21000
          assert result["gas_estimate"] == 21_000
          # Gas limit should include buffer
          assert result["gas_limit"] > result["gas_estimate"]

        {:error, reason} ->
          # Skip test if RPC is not available
          flunk("RPC connection required: #{reason}")
      end
    end
  end

  describe "get_gas_price/1 (integration)" do
    test "gets current gas price for ethereum" do
      case Gas.get_gas_price("ethereum") do
        {:ok, result} ->
          assert is_binary(result["legacy_gas_price"])
          assert String.to_integer(result["legacy_gas_price"]) > 0

          if result["supports_eip1559"] do
            assert is_binary(result["max_fee_per_gas"])
            assert is_binary(result["max_priority_fee_per_gas"])
            assert is_binary(result["base_fee_per_gas"])
          end

        {:error, reason} ->
          flunk("RPC connection required: #{reason}")
      end
    end
  end

  describe "get_fee_history/2 (integration)" do
    test "gets fee history for ethereum" do
      case Gas.get_fee_history(5, "ethereum") do
        {:ok, result} ->
          assert is_integer(result["oldest_block"])
          assert is_list(result["base_fee_per_gas"])
          assert is_list(result["gas_used_ratio"])

        {:error, reason} ->
          flunk("RPC connection required: #{reason}")
      end
    end
  end
end
