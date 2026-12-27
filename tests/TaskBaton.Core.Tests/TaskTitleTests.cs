using Microsoft.VisualStudio.TestTools.UnitTesting;
using TaskBaton.Core;

namespace TaskBaton.Core.Tests;

[TestClass]
[DoNotParallelize]
public sealed class TaskTitleTests
{
    private string root = null!;
    private RelayService service = null!;

    [TestInitialize]
    public void Setup()
    {
        root = Path.Combine(Path.GetTempPath(), "TaskBaton.Tests", Guid.NewGuid().ToString());
        Directory.CreateDirectory(root);
        service = new RelayService(Path.Combine(root, "relay"));
        service.Initialize();
        service.RegisterManual("a", "fixture", "A");
        service.RegisterManual("b", "fixture", "B");
        service.RegisterManual("c", "fixture", "C");
    }

    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(root)) Directory.Delete(root, true);
    }

    private string Work(string name, string text)
    {
        var path = Path.Combine(root, name);
        File.WriteAllText(path, text);
        return path;
    }

    [TestMethod]
    public void TitleComesFromTheFirstMeaningfulRequestLine()
    {
        var task = service.CreateFileHandoff(new("a", "b", Work("one.md", "# 实现登录页\n\n详细说明"))).Task;
        Assert.AreEqual("实现登录页", task.Title);
    }

    [TestMethod]
    public void ConventionalCommitSubjectsAndUnicodeStayReadableWithinTheGeneratedLimit()
    {
        Assert.AreEqual("fix: preserve meeting notes", TaskTitleGenerator.FromText("---\ntitle: hidden\n---\nfix: preserve meeting notes\nMore text"));
        var prefix = new string('a', 58);
        Assert.AreEqual(prefix + "…", TaskTitleGenerator.FromText(prefix + "🧪 trailing text"));
        var first = service.CreateFileHandoff(new("a", "b", Work("one.md", prefix + "abcdef"))).Task;
        var second = service.CreateFileHandoff(new("a", "b", Work("two.md", prefix + "abcdef"))).Task;
        Assert.AreEqual(TaskTitleGenerator.MaxLength, first.Title!.Length);
        Assert.AreEqual(TaskTitleGenerator.MaxLength, second.Title!.Length);
        StringAssert.EndsWith(second.Title, "… (2)");
    }

    [TestMethod]
    public void GeneratedTitlesAreSuffixedWithinTheSameRouteButReusableOnAnotherRoute()
    {
        var first = service.CreateFileHandoff(new("a", "b", Work("one.md", "实现登录页\n\n第一份"))).Task;
        var second = service.CreateFileHandoff(new("a", "b", Work("two.md", "实现登录页\n\n第二份"))).Task;
        var otherRoute = service.CreateFileHandoff(new("b", "c", Work("three.md", "实现登录页\n\n另一条路线"))).Task;

        Assert.AreEqual("实现登录页", first.Title);
        Assert.AreEqual("实现登录页 (2)", second.Title);
        Assert.AreEqual("实现登录页", otherRoute.Title);
    }

    [TestMethod]
    public void ManualRenameRejectsADuplicateOnTheSameRoute()
    {
        var first = service.CreateFileHandoff(new("a", "b", Work("one.md", "实现登录页"))).Task;
        var second = service.CreateFileHandoff(new("a", "b", Work("two.md", "修复注册页"))).Task;

        var error = Assert.ThrowsExactly<RelayException>(() => service.RenameTask(second.TaskId, first.Title!));
        Assert.AreEqual("task_title_duplicate", error.Code);
        Assert.AreEqual("修复注册页", service.Status(second.TaskId).Task.Title);
    }

    [TestMethod]
    public void ManualRenameAllowsTheSameTitleOnAnotherRoute()
    {
        service.CreateFileHandoff(new("a", "b", Work("one.md", "实现登录页")));
        var other = service.CreateFileHandoff(new("b", "c", Work("two.md", "修复注册页"))).Task;

        var renamed = service.RenameTask(other.TaskId, "实现登录页").Task;
        Assert.AreEqual("实现登录页", renamed.Title);
    }
}
