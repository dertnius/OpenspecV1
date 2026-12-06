// Ctrl+K (Cmd+K on macOS) opens the command bar. preventDefault keeps the browser from using the key itself.
export function listen(dotNetRef) {
    const onKeyDown = e => {
        if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && e.key.toLowerCase() === "k") {
            e.preventDefault();
            dotNetRef.invokeMethodAsync("OpenAsync");
        }
    };
    document.addEventListener("keydown", onKeyDown);
    return { dispose: () => document.removeEventListener("keydown", onKeyDown) };
}
