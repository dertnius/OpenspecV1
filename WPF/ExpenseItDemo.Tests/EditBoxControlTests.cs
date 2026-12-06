using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using EditBoxControlLibrary;
using ExpenseItDemo.Tests.Harness;
using Xunit;

namespace ExpenseItDemo.Tests
{
    /// <summary>
    ///     Characterization tests for the edit-box-control spec. The EditBox is hosted in a ListViewItem inside a
    ///     ListView inside an AdornerDecorator that is laid out but never shown. Mouse and keyboard input is simulated
    ///     by raising the routed events the control listens to; real keyboard focus is not available headless.
    /// </summary>
    [Collection(WpfCollection.Name)]
    public class EditBoxControlTests
    {
        private const string TemplateXaml =
            "<ControlTemplate xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' " +
            "xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'>" +
            "<TextBlock x:Name='PART_TextBlockPart' Text='Taxi' />" +
            "</ControlTemplate>";

        /// <summary>KeyEventArgs needs an input source; this one has no window behind it.</summary>
        private sealed class WindowlessSource : PresentationSource
        {
            public override Visual RootVisual { get; set; }

            public override bool IsDisposed => false;

            protected override CompositionTarget GetCompositionTargetCore() => null;
        }

        private sealed class Host
        {
            public EditBox EditBox;
            public ListView ListView;
            public ListViewItem Item;
            public AdornerDecorator Root;
        }

        private static Host BuildHost(bool withTemplate)
        {
            var editBox = new EditBox();
            if (withTemplate)
            {
                editBox.Template = (ControlTemplate)XamlReader.Parse(TemplateXaml);
            }

            var item = new ListViewItem { Content = editBox };
            var listView = new ListView();
            listView.Items.Add(item);
            var root = new AdornerDecorator { Child = listView, Width = 300, Height = 200 };
            Layout(root);
            return new Host { EditBox = editBox, ListView = listView, Item = item, Root = root };
        }

        private static void Layout(FrameworkElement root)
        {
            root.Measure(new Size(300, 200));
            root.Arrange(new Rect(0, 0, 300, 200));
            root.UpdateLayout();
            WpfApp.DoEvents();
        }

        private static TextBlock TextPart(EditBox editBox) =>
            (TextBlock)editBox.Template.FindName("PART_TextBlockPart", editBox);

        private static TextBox EditorOf(EditBox editBox)
        {
            var part = TextPart(editBox);
            var adorner = Assert.Single(AdornerLayer.GetAdornerLayer(part).GetAdorners(part));
            var canvas = (Canvas)VisualTreeHelper.GetChild(adorner, 0);
            return Assert.IsType<TextBox>(Assert.Single(canvas.Children));
        }

        private static void MouseEnter(UIElement target) =>
            target.RaiseEvent(new MouseEventArgs(Mouse.PrimaryDevice, 0) { RoutedEvent = Mouse.MouseEnterEvent });

        private static void MouseUp(UIElement target, MouseButton button) =>
            target.RaiseEvent(new MouseButtonEventArgs(Mouse.PrimaryDevice, 0, button) { RoutedEvent = Mouse.MouseUpEvent });

        /// <summary>Selected row, mouse enters, left click: the documented way into editing mode.</summary>
        private static Host BuildEditingHost()
        {
            var host = BuildHost(true);
            host.Item.IsSelected = true;
            MouseEnter(host.EditBox);
            MouseUp(host.EditBox, MouseButton.Left);
            Assert.True(host.EditBox.IsEditing);
            return host;
        }

        [Fact(DisplayName = "edit-box-control / Initial state")]
        [Trait("Layer", "window")]
        public void InitialState()
        {
            WpfApp.Run(() =>
            {
                var editBox = new EditBox();

                Assert.Null(editBox.Value);
                Assert.False(editBox.IsEditing);
                Assert.Null(typeof(EditBox).GetProperty(nameof(EditBox.IsEditing)).GetSetMethod());
            });
        }

        [Fact(DisplayName = "edit-box-control / Editing state set directly")]
        [Trait("Layer", "window")]
        public void EditingStateSetDirectly()
        {
            WpfApp.Run(() =>
            {
                var host = BuildHost(true);
                Assert.False(host.EditBox.IsEditing);

                host.EditBox.SetValue(EditBox.IsEditingProperty, true);
                Layout(host.Root);

                Assert.True(host.EditBox.IsEditing);
                var editor = EditorOf(host.EditBox);
                Assert.False(editor.IsEnabled);
                Assert.Equal(0, editor.ActualWidth);
                Assert.Equal(0, editor.ActualHeight);
            });
        }

        [Fact(DisplayName = "edit-box-control / EditBox used without a template")]
        [Trait("Layer", "window")]
        public void EditBoxUsedWithoutATemplate()
        {
            WpfApp.Run(() =>
            {
                var host = BuildHost(false);
                host.Item.IsSelected = true;

                Assert.Null(host.EditBox.Template);
                Assert.Equal(0, VisualTreeHelper.GetChildrenCount(host.EditBox));
                Assert.Equal(new Size(0, 0), host.EditBox.DesiredSize);

                MouseEnter(host.EditBox);
                MouseUp(host.EditBox, MouseButton.Left);
                MouseUp(host.EditBox, MouseButton.Left);

                Assert.False(host.EditBox.IsEditing);
            });
        }

        [Fact(DisplayName = "edit-box-control / Template supplies the text part")]
        [Trait("Layer", "window")]
        public void TemplateSuppliesTheTextPart()
        {
            WpfApp.Run(() =>
            {
                var host = BuildHost(true);
                var editor = EditorOf(host.EditBox);

                Assert.False(editor.IsEnabled);
                Assert.Equal(0, editor.ActualWidth);
                Assert.Equal(0, editor.ActualHeight);

                // Two-way binding to the text part, updated on every keystroke.
                Assert.Equal("Taxi", editor.Text);
                editor.Text = "Taxi to airport";
                Assert.Equal("Taxi to airport", TextPart(host.EditBox).Text);
            });
        }

        // Partial: the editor's keyboard focus is not observable without a shown window.
        [Fact(DisplayName = "edit-box-control / Click on a selected row")]
        [Trait("Layer", "window")]
        public void ClickOnASelectedRow()
        {
            WpfApp.Run(() =>
            {
                var host = BuildHost(true);
                host.Item.IsSelected = true;

                MouseEnter(host.EditBox);
                MouseUp(host.EditBox, MouseButton.Left);

                Assert.True(host.EditBox.IsEditing);
                Layout(host.Root);
                Assert.True(EditorOf(host.EditBox).IsEnabled);
            });
        }

        // The row selection that a real first mouse-down does is simulated by setting IsSelected between the
        // MouseEnter and the first MouseUp.
        [Fact(DisplayName = "edit-box-control / First click selects, second click edits")]
        [Trait("Layer", "window")]
        public void FirstClickSelectsSecondClickEdits()
        {
            WpfApp.Run(() =>
            {
                var host = BuildHost(true);
                Assert.False(host.Item.IsSelected);

                MouseEnter(host.EditBox);
                host.Item.IsSelected = true;
                MouseUp(host.EditBox, MouseButton.Left);
                Assert.False(host.EditBox.IsEditing);

                MouseUp(host.EditBox, MouseButton.Left);
                Assert.True(host.EditBox.IsEditing);
            });
        }

        [Fact(DisplayName = "edit-box-control / Right click is ignored")]
        [Trait("Layer", "window")]
        public void RightClickIsIgnored()
        {
            WpfApp.Run(() =>
            {
                var host = BuildHost(true);
                host.Item.IsSelected = true;

                MouseEnter(host.EditBox);
                MouseUp(host.EditBox, MouseButton.Right);

                Assert.False(host.EditBox.IsEditing);
            });
        }

        // The Enter key-down is raised on the editing TextBox directly.
        [Fact(DisplayName = "edit-box-control / Commit with Enter")]
        [Trait("Layer", "window")]
        public void CommitWithEnter()
        {
            WpfApp.Run(() =>
            {
                var host = BuildEditingHost();
                var editor = EditorOf(host.EditBox);
                editor.RaiseEvent(new KeyEventArgs(Keyboard.PrimaryDevice, new WindowlessSource(), 0, Key.Enter)
                    { RoutedEvent = Keyboard.KeyDownEvent });

                Assert.False(host.EditBox.IsEditing);
            });
        }

        // Partial: real focus cannot move headless, so the editor's LostKeyboardFocus event is raised directly.
        [Fact(DisplayName = "edit-box-control / Focus leaves the editor")]
        [Trait("Layer", "window")]
        public void FocusLeavesTheEditor()
        {
            WpfApp.Run(() =>
            {
                var host = BuildEditingHost();
                var editor = EditorOf(host.EditBox);

                editor.RaiseEvent(new KeyboardFocusChangedEventArgs(Keyboard.PrimaryDevice, 0, editor, host.ListView)
                    { RoutedEvent = Keyboard.LostKeyboardFocusEvent });

                Assert.False(host.EditBox.IsEditing);
            });
        }

        [Fact(DisplayName = "edit-box-control / Mouse wheel over the list")]
        [Trait("Layer", "window")]
        public void MouseWheelOverTheList()
        {
            WpfApp.Run(() =>
            {
                var host = BuildEditingHost();

                host.ListView.RaiseEvent(new MouseWheelEventArgs(Mouse.PrimaryDevice, 0, -120)
                    { RoutedEvent = Mouse.MouseWheelEvent });

                Assert.False(host.EditBox.IsEditing);
            });
        }
    }
}
