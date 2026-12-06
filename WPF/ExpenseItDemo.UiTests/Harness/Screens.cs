using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using FlaUI.Core.AutomationElements;
using FlaUI.Core.Definitions;
using FlaUI.Core.Input;
using FlaUI.Core.Tools;
using FlaUI.Core.WindowsAPI;

namespace ExpenseItDemo.UiTests.Harness
{
    /// <summary>
    ///     The ExpenseIt screens as the scenarios see them: main window fields, menus, the Create Expense Report
    ///     dialog with its grid and total, chart windows, MessageBoxes and tooltips. Everything acts through real
    ///     mouse and keyboard input, the way a user would.
    /// </summary>
    public static class Screens
    {
        public const string AppTitle = "ExpenseIt Standalone";
        public const string DialogTitle = "Create Expense Report";
        public const string ChartTitle = "ViewChartWindow";

        // ------------------------------------------------------------------ main window

        public static AutomationElement Email(this AppSession app) => app.ById(app.Main, "emailTextBox");

        public static AutomationElement EmployeeNumber(this AppSession app) => app.ById(app.Main, "employeeNumberTextBox");

        public static ComboBox CostCenter(this AppSession app) => app.ById(app.Main, "costCenterTextBox").AsComboBox();

        public static RadioButton EmployeeType(this AppSession app, string type) =>
            app.ByName(app.Main, type, ControlType.RadioButton).AsRadioButton();

        public static ListBox EmployeeList(this AppSession app) =>
            app.ByName(app.Main, "Employee Name", ControlType.List).AsListBox();

        public static string[] Employees(this AppSession app) =>
            app.EmployeeList().FindAllChildren(cf => cf.ByControlType(ControlType.ListItem)).Select(i => i.Name).ToArray();

        public static Button CreateButton(this AppSession app) => app.ById(app.Main, "createExpenseReportButton").AsButton();

        /// <summary>Clicks a field, selects all and types the text, as a user replacing the value would.</summary>
        public static void SetText(this AppSession app, AutomationElement box, string text)
        {
            box.Click();
            app.Chord(VirtualKeyShort.CONTROL, VirtualKeyShort.KEY_A);
            app.Type(text);
        }

        public static string TextOf(AutomationElement element)
        {
            return element.Patterns.Value.TryGetPattern(out var value) ? value.Value.Value : element.Name;
        }

        public static string HelpText(AutomationElement element) => element.Properties.HelpText.ValueOrDefault ?? string.Empty;

        /// <summary>Opens the cost center drop-down and clicks an item by name.</summary>
        public static void ChooseCostCenter(this AppSession app, string name)
        {
            var combo = app.CostCenter();
            combo.Click();
            app.Settle();
            var item = Retry.WhileNull(() => combo.FindFirstDescendant(cf => cf.ByName(name).And(cf.ByControlType(ControlType.ListItem))),
                AppSession.Timeout).Result ?? throw new InvalidOperationException($"No cost center item '{name}'.");
            item.Click();
            app.Settle();
        }

        public static string SelectedCostCenter(this AppSession app) => app.CostCenter().SelectedItem?.Name;

        // ------------------------------------------------------------------ menus

        /// <summary>Clicks a top-level menu ("File", "Help") and returns it, open.</summary>
        public static MenuItem OpenMenu(this AppSession app, string header)
        {
            var menu = app.ByName(app.Main, header, ControlType.MenuItem).AsMenuItem();
            menu.Click();
            app.Settle();
            return menu;
        }

        /// <summary>The items of an open menu, with "---" for a separator, in display order.</summary>
        public static string[] MenuEntries(this AppSession app, MenuItem menu)
        {
            var entries = Retry.WhileEmpty(() => menu.FindAllChildren(cf =>
                    cf.ByControlType(ControlType.MenuItem).Or(cf.ByControlType(ControlType.Separator))),
                AppSession.Timeout).Result ?? Array.Empty<AutomationElement>();
            return entries.Select(e => e.ControlType == ControlType.Separator ? "---" : e.Name).ToArray();
        }

        public static void ChooseMenu(this AppSession app, string header, string item)
        {
            var menu = app.OpenMenu(header);
            app.ByName(menu, item, ControlType.MenuItem).Click();
            app.Settle();
        }

        // ------------------------------------------------------------------ dialog

        /// <summary>Clicks "Create Expense Report" and waits for the dialog.</summary>
        public static Window OpenDialog(this AppSession app)
        {
            app.CreateButton().Click();
            var dialog = app.WaitForWindow(DialogTitle);
            app.Settle();
            return dialog;
        }

        public static Grid ExpenseGrid(this AppSession app, Window dialog) => app.ById(dialog, "expenseDataGrid1").AsGrid();

        /// <summary>The grid rows as (type, description, cost) cell texts, in display order.</summary>
        public static List<string[]> GridRows(this AppSession app, Window dialog)
        {
            return app.ExpenseGrid(dialog).Rows.Select(r => r.Cells.Select(CellText).ToArray()).ToList();
        }

        public static string CellText(AutomationElement cell)
        {
            if (cell.Patterns.Value.TryGetPattern(out var value) && !string.IsNullOrEmpty(value.Value.Value))
            {
                return value.Value.Value;
            }

            var text = cell.FindFirstDescendant(cf => cf.ByControlType(ControlType.Text).Or(cf.ByControlType(ControlType.Edit)));
            return text == null ? cell.Name : TextOf(text);
        }

        /// <summary>The cell in a column (0 type, 1 description, 2 cost) of the row whose description matches.</summary>
        public static GridCell Cell(this AppSession app, Window dialog, string description, int column)
        {
            var row = app.ExpenseGrid(dialog).Rows.FirstOrDefault(r => CellText(r.Cells[1]) == description)
                      ?? throw new InvalidOperationException($"No grid row with the description '{description}'.");
            return row.Cells[column];
        }

        /// <summary>Clicks a cell, F2 to edit, replaces its text and presses Enter to commit.</summary>
        public static void EditCell(this AppSession app, GridCell cell, string text, bool commit = true)
        {
            cell.Click();
            app.Press(VirtualKeyShort.F2);
            app.Chord(VirtualKeyShort.CONTROL, VirtualKeyShort.KEY_A);
            app.Type(text);
            if (commit)
            {
                app.Press(VirtualKeyShort.ENTER);
            }
        }

        public static Button DialogButton(this AppSession app, Window dialog, string name) =>
            app.ByName(dialog, name, ControlType.Button).AsButton();

        public static Button AddExpense(this AppSession app, Window dialog) => app.ById(dialog, "addExpenseButton").AsButton();

        public static Button ViewChart(this AppSession app, Window dialog) => app.ById(dialog, "viewExpenseButton").AsButton();

        /// <summary>The number shown after "Total Expenses ($):" in a dialog or chart window.</summary>
        public static string Total(this AppSession app, Window window)
        {
            var texts = Retry.WhileEmpty(() => window.FindAllDescendants(cf => cf.ByControlType(ControlType.Text)),
                AppSession.Timeout).Result ?? Array.Empty<AutomationElement>();
            for (var i = 0; i < texts.Length - 1; i++)
            {
                if (Normalize(texts[i].Name) == "Total Expenses ($):")
                {
                    return Normalize(texts[i + 1].Name);
                }
            }

            throw new InvalidOperationException($"No 'Total Expenses ($):' text in '{window.Title}'.");
        }

        /// <summary>Waits until the total shows the expected value (bindings update asynchronously) and returns it.</summary>
        public static string WaitForTotal(this AppSession app, Window window, string expected)
        {
            Retry.WhileFalse(() => app.Total(window) == expected, TimeSpan.FromSeconds(3), TimeSpan.FromMilliseconds(100));
            return app.Total(window);
        }

        // ------------------------------------------------------------------ chart

        /// <summary>
        ///     The bars of a chart (the chart window's "Expenses Chart" or the preview inside "View Chart"), as
        ///     (description, cost) labels in display order. The labels sit in data templates, which UI Automation
        ///     keeps out of the control view, so this walks the raw view.
        ///     <c>Top</c> is the screen y of the cost label, which sits at the top of its bar (the bar is
        ///     bottom-aligned and as high as the cost): a smaller Top is a taller bar.
        /// </summary>
        public static List<(string Description, string Cost, int Top)> ChartBars(this AppSession app, AutomationElement chart)
        {
            var texts = new List<AutomationElement>();
            var walker = app.Automation.TreeWalkerFactory.GetRawViewWalker();

            void Walk(AutomationElement element)
            {
                for (var child = walker.GetFirstChild(element); child != null; child = walker.GetNextSibling(child))
                {
                    if (child.ControlType == ControlType.Text && !string.IsNullOrWhiteSpace(child.Name))
                    {
                        texts.Add(child);
                    }

                    Walk(child);
                }
            }

            Walk(chart);
            // Each bar shows its description, then its cost. The preview's button label ("_View Chart" in the raw
            // view, with its access-key marker) is not a bar.
            texts.RemoveAll(t => Normalize(t.Name).Replace("_", string.Empty) == "View Chart");
            var bars = new List<(string, string, int)>();
            for (var i = 0; i + 1 < texts.Count; i += 2)
            {
                bars.Add((Normalize(texts[i].Name), Normalize(texts[i + 1].Name), texts[i + 1].BoundingRectangle.Top));
            }

            return bars;
        }

        public static AutomationElement ChartIn(this AppSession app, Window chartWindow) =>
            app.ByName(chartWindow, "Expenses Chart");

        /// <summary>Presses "View Chart" and waits for the new chart window.</summary>
        public static Window OpenChart(this AppSession app, Window dialog)
        {
            var before = app.AppWindows().Count(w => w.Name == ChartTitle);
            app.ViewChart(dialog).Click();
            Retry.WhileFalse(() => app.AppWindows().Count(w => w.Name == ChartTitle) > before, AppSession.Timeout);
            app.Settle();
            return app.AppWindows().Last(w => w.Name == ChartTitle).AsWindow();
        }

        // ------------------------------------------------------------------ message boxes, tooltips, focus

        /// <summary>Waits for a MessageBox (Win32 dialog class #32770) with this title.</summary>
        public static Window WaitForMessageBox(this AppSession app, string title)
        {
            var box = Retry.WhileNull(
                () => app.AppWindows().FirstOrDefault(w => w.ClassName == "#32770" && w.Name == title),
                AppSession.Timeout, TimeSpan.FromMilliseconds(100)).Result;
            return box?.AsWindow() ?? throw new InvalidOperationException($"No message box titled '{title}' appeared.");
        }

        public static bool HasMessageBox(this AppSession app) => app.AppWindows().Any(w => w.ClassName == "#32770");

        /// <summary>True when the main window is disabled for input, as a modal dialog leaves its owner.</summary>
        public static bool MainIsBlocked(this AppSession app) =>
            !Foreground.AcceptsInput(app.Main.Properties.NativeWindowHandle.ValueOrDefault);

        public static string MessageText(Window box) =>
            string.Join(" ", box.FindAllChildren(cf => cf.ByControlType(ControlType.Text)).Select(t => t.Name));

        /// <summary>The MessageBox's own buttons; the title bar's Close button is not one of them.</summary>
        public static string[] MessageButtons(Window box) =>
            box.FindAllChildren(cf => cf.ByControlType(ControlType.Button)).Select(b => b.Name).ToArray();

        /// <summary>Moves the mouse onto an element and waits for the app's tooltip; returns its text.</summary>
        public static string Hover(this AppSession app, AutomationElement element)
        {
            // WPF opens a tooltip on mouse movement: come in from outside, in case the mouse already rests on the
            // element (for example after clicking into it).
            var bounds = element.BoundingRectangle;
            Mouse.MoveTo(bounds.Left + bounds.Width / 2, Math.Max(0, bounds.Top - 40));
            Wait.UntilInputIsProcessed(TimeSpan.FromMilliseconds(200));
            Mouse.MoveTo(element.GetClickablePoint());
            // A WPF tooltip lives in an unnamed popup window of the app; the ToolTip element is inside it.
            var tip = Retry.WhileNull(
                () => app.AppWindows()
                    .Where(w => w.ControlType == ControlType.ToolTip || string.IsNullOrEmpty(w.Name))
                    .Select(w => w.ControlType == ControlType.ToolTip ? w : w.FindFirstDescendant(cf => cf.ByControlType(ControlType.ToolTip)))
                    .FirstOrDefault(t => t != null),
                TimeSpan.FromSeconds(5), TimeSpan.FromMilliseconds(100)).Result;
            app.Settle();
            if (tip == null)
            {
                return null;
            }

            var inner = tip.FindAllDescendants(cf => cf.ByControlType(ControlType.Text)).Select(t => Normalize(t.Name));
            return string.Join(" ", new[] { Normalize(tip.Name) }.Concat(inner).Where(s => s.Length > 0).Distinct());
        }

        public static AutomationElement Focused(this AppSession app) => app.Automation.FocusedElement();

        /// <summary>True when the focused element is this element or inside it (a text box's inner parts, a cell editor).</summary>
        public static bool HasFocusWithin(this AppSession app, AutomationElement element)
        {
            var walker = app.Automation.TreeWalkerFactory.GetRawViewWalker();
            for (var e = app.Focused(); e != null; e = walker.GetParent(e))
            {
                if (e.Equals(element))
                {
                    return true;
                }
            }

            return false;
        }

        public static string Normalize(string s) => Regex.Replace(s ?? string.Empty, @"\s+", " ").Trim();
    }
}
