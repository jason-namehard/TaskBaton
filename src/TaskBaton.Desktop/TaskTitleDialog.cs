using System.Windows;
using TaskBaton.Core;

namespace TaskBaton.Desktop;

/// <summary>A small dialog for the user-provided task title. No model is involved.</summary>
public sealed class TaskTitleDialog : Window
{
    public string? Result { get; private set; }

    public TaskTitleDialog(Window owner, RelayService service, string taskId, string initial, string language)
    {
        var ui = new EntryDialogLayout(this, owner, UiText.Translate("Rename task", language), language);
        ui.Body.Children.Add(ui.Note("Titles are unique for the same sender → recipient route; another route may reuse the same title."));
        var title = ui.Field(ui.Body, "Task title", "TaskTitleInput", initial);
        title.SelectAll();
        ui.Button(ui.Actions, "Save title", "SaveTaskTitle", () =>
        {
            if (string.IsNullOrWhiteSpace(title.Text))
                throw new RelayException("task_title_required", ui.T("Task title cannot be empty."));
            service.RenameTask(taskId, title.Text);
            Result = TaskTitleGenerator.Normalize(title.Text);
            DialogResult = true;
        }, true);
        var cancel = ui.Button(ui.Actions, "Cancel", "CancelTaskTitle", () => DialogResult = false);
        cancel.IsCancel = true;
    }
}
