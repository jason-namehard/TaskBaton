using Microsoft.VisualStudio.TestTools.UnitTesting;
using TaskBaton.Core;

namespace TaskBaton.Core.Tests;

[TestClass]
public sealed class ReceiptToleranceTests
{
    private static string Receipt(string extra) => $$"""
        {"task_id":"task-1","attempt_id":"attempt-1","sender":"agent-b","turn":1,"status":"done"{{extra}}}
        """;

    [TestMethod]
    public void BulletedOpenItemsStringBecomesAnArray()
    {
        var receipt = ManualTransfers.ParseReceipt(Receipt("""
            ,"outcome":"changes_requested","open_items":"- 第一项\n- 第二项"
            """));

        CollectionAssert.AreEqual(new[] { "第一项", "第二项" }, receipt.OpenItems);
    }

    [TestMethod]
    public void NumberedOpenItemsStringBecomesAnArray()
    {
        var receipt = ManualTransfers.ParseReceipt(Receipt("""
            ,"outcome":"changes_requested","open_items":"1. 缺少测试\n2) 说明未更新"
            """));

        CollectionAssert.AreEqual(new[] { "缺少测试", "说明未更新" }, receipt.OpenItems);
    }

    [TestMethod]
    public void OpenItemsStringArraySerializedAsTextIsAccepted()
    {
        var receipt = ManualTransfers.ParseReceipt(Receipt("""
            ,"outcome":"changes_requested","open_items":"[\"a\",\"b\"]"
            """));

        CollectionAssert.AreEqual(new[] { "a", "b" }, receipt.OpenItems);
    }

    [TestMethod]
    public void NoneOpenItemsBecomesEmpty()
    {
        var receipt = ManualTransfers.ParseReceipt(Receipt("""
            ,"outcome":"approved","open_items":"none"
            """));

        Assert.IsEmpty(receipt.OpenItems!);
    }

    [TestMethod]
    public void DeliverableArrayBecomesATextSummary()
    {
        var receipt = ManualTransfers.ParseReceipt(Receipt("""
            ,"outcome":"accepted","deliverable":["out/app.zip","说明在 README"]
            """));

        Assert.AreEqual("out/app.zip; 说明在 README", receipt.Deliverable);
    }

    [TestMethod]
    public void ProtocolReceiptWithStringOpenItemsIsNormalized()
    {
        var receipt = ManualTransfers.ParseReceipt("""
            {"handoff_version":"1","handoff_id":"h","task_id":"task-1","attempt_id":"attempt-1","turn":0,
             "sender":"agent-b","written_at":"2026-11-13T02:12:00Z","idempotency_key":"k",
             "status":"done","outcome":"changes_requested","needs_reply":true,
             "open_items":"- 第一项\n- 第二项","next_action":"请修改"}
            """);

        CollectionAssert.AreEqual(new[] { "第一项", "第二项" }, receipt.OpenItems);
    }

    [TestMethod]
    public void BooleanAndNumberStringsAreNormalized()
    {
        var receipt = ManualTransfers.ParseReceipt("""
            {"task_id":"task-1","attempt_id":"attempt-1","sender":"agent-b","turn":"2","status":"DONE","needs_reply":"false","task_complete":"true"}
            """);

        Assert.AreEqual(2, receipt.Turn);
        Assert.AreEqual("done", receipt.Status);
        Assert.IsFalse(receipt.NeedsReply);
        Assert.IsTrue(receipt.TaskComplete);
    }
}
