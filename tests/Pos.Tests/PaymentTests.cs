using Pos;
using Xunit;

namespace Pos.Tests;

public class PaymentTests
{
    [Theory]
    [InlineData(9000, 9000)]
    [InlineData(9000, 10000)]
    public void Cash_accepts_exact_and_excess_tender(long due, long tender)
    {
        var cash = Payment.Create("TIEN_MAT");
        Assert.Equal("THANH_CONG", cash.Authorize(due, tender, "success"));
    }

    [Fact]
    public void Cash_rejects_short_tender()
    {
        var cash = Payment.Create("TIEN_MAT");
        Assert.Throws<Rule>(() => cash.Authorize(9000, 8999, "success"));
    }

    [Theory]
    [InlineData("THE", "success", "THANH_CONG")]
    [InlineData("THE", "fail", "THAT_BAI")]
    [InlineData("THE", "pending", "CHO_XAC_MINH")]
    [InlineData("QR", "success", "THANH_CONG")]
    [InlineData("QR", "fail", "THAT_BAI")]
    [InlineData("QR", "pending", "CHO_XAC_MINH")]
    public void Non_cash_maps_verified_simulator_outcome(string method, string scenario, string expected)
    {
        var payment = Payment.Create(method);
        Assert.Equal(expected, payment.Authorize(10000, 0, scenario));
    }

    [Fact]
    public void Factory_rejects_unrecognised_method()
    {
        Assert.Throws<Rule>(() => Payment.Create("CHIA_PHUONG_THUC"));
    }

    [Fact]
    public void Gateway_rejects_unrecognised_outcome()
    {
        var qr = Payment.Create("QR");
        Assert.Throws<Rule>(() => qr.Authorize(10000, 0, "khong-ro"));
    }
}
