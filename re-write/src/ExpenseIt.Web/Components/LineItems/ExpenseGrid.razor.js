// Focuses a grid cell by its data-cell key. The grid may render the cell a frame later (a new row after Add Expense),
// so retry for a few animation frames.
export function focusCell(key) {
    let tries = 30;
    const attempt = () => {
        const cell = document.querySelector(`[data-cell="${key}"]`);
        if (cell) {
            cell.focus();
        } else if (--tries > 0) {
            requestAnimationFrame(attempt);
        }
    };
    attempt();
}
