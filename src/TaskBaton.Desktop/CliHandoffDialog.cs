using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using TaskBaton.Core;

namespace TaskBaton.Desktop;

public sealed class CliHandoffDialog : Window
{
    public CliHandoffRequest? Result { get; private set; }
    public SessionRecord? Origin { get; private set; }
    public SessionRecord? Target { get; private set; }
    public string OriginBinding { get; private set; }="user_selected";
    public bool OriginNewSession { get; private set; }=true;
    public string TargetBinding { get; private set; }="user_selected";

    public CliHandoffDialog(Window owner,RelayService service,string language)
    {
        var ui=new EntryDialogLayout(this,owner,UiText.Translate("New task",language),language);
        ui.Body.Children.Add(ui.Note("Both sides can start a new conversation or use an existing one. With a verified bridge, Relay sends turns automatically; otherwise copy the prompt. A real call may incur model charges."));
        ui.Body.Children.Add(ui.Note("Fill this form in three steps: 1) choose the two Agents, 2) choose how the task runs, 3) write the first prompt."));
        ui.Body.Children.Add(ui.Note("Sender owns the request and replies; recipient handles the first turn unless a planned step starts elsewhere."));
        var agents=service.Agents().Select(a=>new HandoffAgentOption(a.AgentId,a.DisplayName??a.AgentId)).ToArray();
        ComboBox AgentChoice(string label,string name,int index)
        {
            ui.Body.Children.Add(ui.Note(label));
            var choice=new ComboBox{Name=name,ItemsSource=agents,DisplayMemberPath="Name",SelectedValuePath="Id",SelectedIndex=index,MinHeight=38};
            AutomationProperties.SetAutomationId(choice,name);ui.Body.Children.Add(choice);return choice;
        }
        var from=AgentChoice("Sender","CliTaskFrom",0);
        var originCreate=new RadioButton{Name="CliTaskOriginNewSession",Content=ui.T("New conversation"),IsChecked=true,Margin=new(0,4,0,4)};
        var originExisting=new RadioButton{Name="CliTaskOriginExistingSession",Content=ui.T("Use existing conversation"),Margin=new(0,2,0,6)};
        ui.Body.Children.Add(originCreate);ui.Body.Children.Add(originExisting);
        var originLabel=ui.Note("New conversation");ui.Body.Children.Add(originLabel);
        var chooseOrigin=ui.Button(ui.Body,"Choose source conversation","CliTaskOrigin",()=>
        {
            if(from.SelectedValue is not string id)throw new RelayException("agent_required",ui.T("Select an Agent."));
            var picker=new SessionPickerDialog(this,service,id,language);
            if(picker.ShowDialog()!=true)return;
            Origin=picker.SelectedSession;OriginBinding=picker.Binding;originLabel.Text=(Origin!.Title??Origin.SessionId)+"\n"+Origin.Cwd;
        });
        chooseOrigin.IsEnabled=false;
        originCreate.Checked+=(_,_)=>{chooseOrigin.IsEnabled=false;Origin=null;originLabel.Text=ui.T("New conversation");};
        originExisting.Checked+=(_,_)=>chooseOrigin.IsEnabled=true;
        var to=AgentChoice("Recipient","CliTaskTo",Math.Min(1,agents.Length-1));
        var bridgeCard=BridgePresentation.Card(this,"CliTaskBridgeCard");ui.Body.Children.Add(bridgeCard);
        var imageDelivery=ui.Note("Images are saved with the task. The recipient Agent needs image-reading support.");
        imageDelivery.Name="CliTaskImageDelivery";AutomationProperties.SetAutomationId(imageDelivery,imageDelivery.Name);
        ui.Body.Children.Add(imageDelivery);
        void ShowBridge()
        {
            if(to.SelectedItem is not HandoffAgentOption recipient)return;
            var bridge=service.Bridge(recipient.Id);
            BridgePresentation.Show(bridgeCard,bridge,recipient.Name,ui.T);
            var extension=service.CliExtension(recipient.Id);
            var message=extension is null||bridge.State=="blocked"?"Images are saved with the task. This Agent receives image paths and must be able to open images.":
                CliRecipes.ImageDeliveryMode(extension.Recipe) switch
                {
                    "acp"=>"Images are saved with the task. This Agent must report image support and the model must be able to read images.",
                    "dsh-desktop"=>"Images are saved with the task. Images are sent directly; the model must be able to read them.",
                    _=>"Images are saved with the task. This Agent receives image paths and must be able to open images."
                };
            imageDelivery.Text=ui.T(message);
        }
        ShowBridge();
        var create=new RadioButton{Name="CliTaskNewSession",Content=ui.T("New conversation"),IsChecked=true,Margin=new(0,8,0,8)};
        var existing=new RadioButton{Name="CliTaskExistingSession",Content=ui.T("Use existing conversation"),Margin=new(0,4,0,8)};
        ui.Body.Children.Add(create);ui.Body.Children.Add(existing);
        var targetLabel=ui.Note("New conversation");ui.Body.Children.Add(targetLabel);
        var newCwd=ui.Field(ui.Body,"New conversation folder (optional)","CliTaskNewCwd");
        var choose=ui.Button(ui.Body,"Choose existing conversation","CliTaskTarget",()=>
        {
            if(to.SelectedValue is not string id)throw new RelayException("agent_required",ui.T("Select an Agent."));
            var picker=new SessionPickerDialog(this,service,id,language,Origin?.Cwd);
            if(picker.ShowDialog()!=true)return;
            Target=picker.SelectedSession;TargetBinding=picker.Binding;targetLabel.Text=(Target!.Title??Target.SessionId)+"\n"+Target.Cwd;
        });choose.IsEnabled=false;
        create.Checked+=(_,_)=>{choose.IsEnabled=false;newCwd.IsEnabled=true;};existing.Checked+=(_,_)=>{choose.IsEnabled=true;newCwd.IsEnabled=false;};
        from.SelectionChanged+=(_,_)=>{Origin=null;originCreate.IsChecked=true;originLabel.Text=ui.T("New conversation");};
        to.SelectionChanged+=(_,_)=>{Target=null;targetLabel.Text=ui.T("New conversation");create.IsChecked=true;ShowBridge();};
        var composer=new ImageComposer(this,language,message=>
        {
            ui.Status.Text=message;
            ThemedMessageBox.Show(this,message,ui.T("Cannot attach file"),MessageBoxButton.OK,MessageBoxImage.Warning);
        });
        var prompt=composer.PromptTextBox;
        ui.Body.Children.Add(new Label{Content=ui.T("First prompt"),Target=prompt,Padding=new(0,0,0,2)});
        ui.Body.Children.Add(composer);
        ui.Body.Children.Add(ui.Note("This prompt starts the task; it is not a standing to-do list. Current-turn requirements and open items appear in the task details."));
        ui.Body.Children.Add(ui.Note("Paste or drop images into the first prompt."));
        composer.AttachmentsChanged+=(_,_)=>ui.Status.Text="";
        var options=new CollaborationOptionsPanel(ui,ui.Body,"CliTask",service.Settings().TaskTimeoutMinutes,true,from,to);
        ui.Body.Children.Add(ui.Note("Both sides' conversation choices stay bound to this task. New conversations are created when Relay sends the first turn."));
        ui.Button(ui.Actions,"Create task","SendCliTask",()=>
        {
            if(from.SelectedValue is not string sender||to.SelectedValue is not string recipient)throw new RelayException("agent_required",ui.T("Select an Agent."));
            if(sender==recipient)throw new RelayException("manual_same_agent",ui.T("Sender and recipient must be different."));
            var images=composer.Images;
            if(string.IsNullOrWhiteSpace(prompt.Text)&&images.Length==0)throw new RelayException("cli_work_required",ui.T("Enter the first prompt."));
            var choice=options.Build(sender,recipient);
            var dedicatedTarget=choice.Collaboration is {IndependentAcceptance:true} review&&review.AuthorId==sender;
            if(!dedicatedTarget&&existing.IsChecked==true&&Target is null)
                throw new RelayException("session_selection_required",ui.T("Select a conversation first."));
            var originNew=originCreate.IsChecked==true;
            var senderUsed=choice.Collaboration is {} loop&&(loop.AuthorId==sender||loop.ReviewerId==sender)||
                choice.RelayPlan?.Steps.Any(step=>step.AgentId==sender)==true;
            if(senderUsed&&!originNew&&Origin is null)
                throw new RelayException("session_selection_required",ui.T("Select a conversation first."));
            OriginNewSession=originNew;
            Result=new(sender,recipient,prompt.Text,Origin?.SessionId,existing.IsChecked==true&&!dedicatedTarget?Target!.SessionId:null,
                false,Origin?.Cwd,existing.IsChecked==true?Target?.Cwd:string.IsNullOrWhiteSpace(newCwd.Text)?null:newCwd.Text.Trim(),
                choice.Collaboration,choice.AutoDeliver,choice.TurnTimeoutMinutes,images.Length>0?images:null,choice.RelayPlan,originNew);
            DialogResult=true;
        },true);
        var cancel=ui.Button(ui.Actions,"Cancel","CancelCliTask",()=>DialogResult=false);cancel.IsCancel=true;
    }
}
