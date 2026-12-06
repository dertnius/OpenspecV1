# OpenSpec: a full feature and fix cycle with .NET, Dapper and Copilot CLI

Based on the current OpenSpec docs (README, opsx.md, cli.md, supported-tools, customization). The example is an Orders service: .NET 9 Minimal API, Dapper, SQL Server.

## 1. How OpenSpec works

- **Living specs per capability** in `openspec/specs/`, plus **change proposals that hold deltas** in `openspec/changes/`.
- **Workflow:** propose → apply → archive. Explore, update and verify are optional.
- **Brownfield-friendly:** `archive` merges the deltas into `openspec/specs/`, so the specs always describe current behavior.
- **Light:** each change is proposal.md, design.md, tasks.md and delta specs.
- **Runtime:** Node 22.20+ (`npm`), or an install script.

A bug fix is just a small change that edits one requirement.

## 2. Setup

```powershell
irm https://openspec.dev/cli/install.ps1 | iex      # or: npm i -g @fission-ai/openspec@latest
cd Orders
openspec init --tools github-copilot --scope project   # add --copilot-cloud for the cloud coding agent
```

Tested with OpenSpec 2.3.0. This creates:

```
openspec/
  config.yaml                 # project context and rules
  specs/                      # source of truth, one folder per capability
  changes/                    # in-flight proposals
    archive/YYYY-MM-DD-<name>/
.agents/
  skills/openspec*/SKILL.md   # 7 skills: /openspec-propose, /openspec-apply-change, ...
```

**Use `--scope project`.** Without it, 2.3.0 puts the skills in `~/.agents/skills/` in your home folder, not in the repo. In a devcontainer that folder is lost on rebuild. With the flag, the skills are committed with the repo.

In Copilot CLI, use the skills: `/openspec-propose`, or just "use the openspec-propose skill to…". You can also run the `openspec` CLI commands yourself. Type `/skills` in Copilot CLI to check that it found them.

### `openspec/config.yaml`: project rules

```yaml
schema: spec-driven

context: |
  .NET 9 ASP.NET Core Minimal APIs, vertical slices in Features/<Name>/.
  Data access: Dapper + Microsoft.Data.SqlClient only, no EF Core.
  All SQL parameterized; SQL as const strings in the slice.
  Migrations: DbUp scripts in db/migrations, numbered, never edited after merge.
  Tests: xUnit + FluentAssertions + Testcontainers (real SQL Server), no mocked IDbConnection.
  Errors: RFC 7807 ProblemDetails.
  Build: dotnet build   Test: dotnet test

rules:
  proposal:
    - State whether a DB migration is needed and whether it is backward compatible
    - Link the GitHub issue for bug fixes
  specs:
    - Every requirement has at least one Scenario with WHEN/THEN
    - Bug fixes MODIFY the existing requirement; they do not add a new capability
  design:
    - Show the exact SQL for every new or changed query and its transaction boundary
    - Call out concurrency (conditional UPDATE / rowversion)
  tasks:
    - Test task before each implementation task
    - Bug fixes start with a Regression_<issue#>_ test that fails on main

operations:
  apply:
    guidance:
      - Run focused tests (dotnet test --filter) before the full suite
      - Tick tasks.md checkboxes as each task completes
```

`context` is injected into every artifact OpenSpec generates. Each `rules` entry is injected only into the artifact it is keyed to.

### Bootstrapping specs for existing code (brownfield)

```
copilot
> Use the openspec-explore skill. Read Features/ListOrders and Features/PlaceOrder and
  write the current behavior as baseline specs in openspec/specs/order-listing/spec.md
  and openspec/specs/order-placement/spec.md. Describe only what the code does today.
```

```powershell
openspec validate --specs --strict
```

## 3. Full cycle: a FEATURE (order cancellation)

### Propose

```
copilot
> /openspec-propose add-order-cancellation: customers can cancel within 30 minutes of
  placing an order; shipped orders can't be cancelled; reason required; restore stock.
  Two concurrent cancels must restore stock once.
```

If requirements are fuzzy, run `/openspec-explore` first to clarify them.

This generates `openspec/changes/add-order-cancellation/`:

**proposal.md**

```markdown
## Why
Customers who order by mistake must contact support today (~40 tickets/week).
## What Changes
- New endpoint POST /orders/{id}/cancel
- New columns Orders.CancelledAt, Orders.CancellationReason (additive migration, backward compatible)
## Impact
Capabilities: order-cancellation (new). Code: Features/CancelOrder, db/migrations/0007.
```

**specs/order-cancellation/spec.md**: the delta for a new capability.

```markdown
## ADDED Requirements

### Requirement: Cancel within window
The system SHALL allow cancelling an order in status Placed when fewer than 30 minutes
(server UTC) have passed since PlacedAt, and SHALL restore stock for every line item.

#### Scenario: Cancel inside window
- **WHEN** a customer cancels an order placed 5 minutes ago with reason "mistake"
- **THEN** status is Cancelled, CancelledAt and CancellationReason are stored, stock is restored

#### Scenario: Window expired
- **WHEN** a customer cancels an order placed 31 minutes ago
- **THEN** the API returns 409 with title "cancellation window expired"

#### Scenario: Concurrent cancel
- **WHEN** two cancel requests for the same order arrive at the same time
- **THEN** exactly one succeeds and stock is restored exactly once

### Requirement: Shipped orders are final
The system SHALL reject cancellation of Shipped orders with 409.

#### Scenario: Shipped
- **WHEN** a customer cancels a Shipped order
- **THEN** the API returns 409 "already shipped" and nothing changes
```

**design.md** holds the migration, the conditional-UPDATE SQL, the restock JOIN and the transaction boundary:

```markdown
## Data
Migration 0007_AddOrderCancellation.sql:
  ALTER TABLE dbo.Orders ADD CancelledAt datetime2(3) NULL, CancellationReason nvarchar(500) NULL;
## Concurrency
Single UPDATE ... WHERE Id=@OrderId AND Status='Placed' AND PlacedAt > @Cutoff.
Rows affected = 1 → restock in the same transaction. Rows affected = 0 → re-read to decide 404/409.
## Transaction
Cancel UPDATE + restock UPDATE in one SqlTransaction; commit only if both succeed.
```

**tasks.md** lists test tasks first, then the handler, then the endpoint:

```markdown
- [ ] 1.1 Migration 0007_AddOrderCancellation.sql
- [ ] 2.1 Test: cancel inside window restores stock (failing)
- [ ] 2.2 Test: window expired and shipped return 409 (failing)
- [ ] 2.3 Test: concurrent cancel restores stock once (failing)
- [ ] 3.1 CancelOrderHandler (Dapper, transaction)
- [ ] 3.2 Endpoint POST /orders/{id}/cancel + validation + ProblemDetails
- [ ] 3.3 dotnet test full suite
```

Check it before writing code:

```powershell
openspec validate add-order-cancellation --strict
openspec show add-order-cancellation --deltas-only
```

Review proposal.md and design.md in the PR at this point, before any code exists. This is the cheapest place to catch a wrong design.

### Apply

```
> /openspec-apply-change add-order-cancellation
```

Copilot works through tasks.md and writes the migration, the tests, `CancelOrderHandler` (Dapper, conditional UPDATE, restock in the same transaction) and the endpoint. It ticks the checkboxes as it goes. What it should produce, following `config.yaml`:

**`db/migrations/0007_AddOrderCancellation.sql`**

```sql
ALTER TABLE dbo.Orders ADD
    CancelledAt        datetime2(3)  NULL,
    CancellationReason nvarchar(500) NULL;
```

**`Features/CancelOrder/CancelOrderHandler.cs`**

```csharp
public sealed record CancelOrderCommand(Guid OrderId, string Reason);

public sealed class CancelOrderHandler(IDbConnectionFactory db, TimeProvider clock)
{
    private const string CancelSql = """
        UPDATE dbo.Orders
        SET Status = 'Cancelled', CancelledAt = @Now, CancellationReason = @Reason
        WHERE Id = @OrderId AND Status = 'Placed' AND PlacedAt > @Cutoff;
        """;

    private const string RestockSql = """
        UPDATE p SET p.Stock = p.Stock + oi.Quantity
        FROM dbo.Products p
        JOIN dbo.OrderItems oi ON oi.ProductId = p.Id
        WHERE oi.OrderId = @OrderId;
        """;

    private const string StateSql =
        "SELECT Status, PlacedAt FROM dbo.Orders WHERE Id = @OrderId;";

    public async Task<CancelResult> Handle(CancelOrderCommand cmd, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        await using var conn = await db.CreateAsync(ct);
        await using var tx = await conn.BeginTransactionAsync(ct);

        var p = new { cmd.OrderId, cmd.Reason, Now = now, Cutoff = now.AddMinutes(-30) };

        // Conditional UPDATE = atomic guard; a concurrent second cancel affects 0 rows
        var rows = await conn.ExecuteAsync(new CommandDefinition(CancelSql, p, tx, cancellationToken: ct));
        if (rows == 1)
        {
            await conn.ExecuteAsync(new CommandDefinition(RestockSql, p, tx, cancellationToken: ct));
            await tx.CommitAsync(ct);
            return CancelResult.Ok;
        }

        var state = await conn.QuerySingleOrDefaultAsync<(string Status, DateTime PlacedAt)?>(
            new CommandDefinition(StateSql, p, tx, cancellationToken: ct));
        await tx.RollbackAsync(ct);

        return state switch
        {
            null                    => CancelResult.NotFound,
            { Status: "Shipped" }   => CancelResult.AlreadyShipped,
            { Status: "Cancelled" } => CancelResult.AlreadyCancelled,
            _                       => CancelResult.WindowExpired
        };
    }
}
```

**Test (written first, task 2.3)**, using xUnit + Testcontainers:

```csharp
[Fact]
public async Task Concurrent_cancel_restores_stock_once()
{
    var orderId = await Seed.OrderWithItem(_db, productStock: 10, qty: 3, placedAgo: TimeSpan.FromMinutes(5));

    var results = await Task.WhenAll(
        _handler.Handle(new(orderId, "dup"), default),
        _handler.Handle(new(orderId, "dup"), default));

    results.Count(r => r == CancelResult.Ok).Should().Be(1);
    (await Seed.StockOf(_db, Seed.ProductId)).Should().Be(13);
}
```

Headless or CI style:

```powershell
copilot -p "Use the openspec-apply-change skill for add-order-cancellation" `
  --allow-tool 'shell(dotnet)' --allow-tool 'shell(openspec)' --allow-tool 'write' `
  --deny-tool 'shell(git push)'
```

If the design changes mid-way (for example, you switch to rowversion), run `/openspec-update-change`. It edits only the artifacts and asks before each edit.

### Verify and archive

```powershell
dotnet test
openspec status --change add-order-cancellation     # every task [x]
```

```
> /openspec-verify-change add-order-cancellation    # expanded profile: checks code against scenarios
```

`verify` is only in the expanded profile. Enable it with `openspec config profile`, then `openspec update`.

After the PR merges:

```powershell
openspec archive add-order-cancellation --yes
```

`archive` validates the change, merges the delta into `openspec/specs/order-cancellation/spec.md`, and moves the change to `changes/archive/2026-12-05-add-order-cancellation/`. Commit that. The living spec now describes cancellation as current behavior.

## 4. Full cycle: a FIX (issue #142, duplicate orders and wrong totals)

**Bug:** `GET /orders?customerId=…` returns **duplicate orders** and **wrong totals** when an order has several items.

Root cause, a classic Dapper mistake:

```csharp
// BEFORE: JOIN returns one row per item; QueryAsync<Order> maps each row as a separate Order
const string Sql = """
    SELECT o.Id, o.PlacedAt, o.Status, oi.Quantity * oi.UnitPrice AS Total
    FROM dbo.Orders o JOIN dbo.OrderItems oi ON oi.OrderId = o.Id
    WHERE o.CustomerId = @CustomerId
    ORDER BY o.PlacedAt DESC
    OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;   -- also paginates items, not orders!
    """;
```

The fix **modifies the existing requirement** in `openspec/specs/order-listing/spec.md` instead of creating a new capability.

### Propose the fix

```
copilot
> /openspec-propose fix-order-listing-duplicates for issue #142 (read it via GitHub MCP).
  Root-cause it first: check the SQL in Features/ListOrders. Modify the existing
  order-listing requirement; don't add a new capability.
```

**proposal.md**

```markdown
## Why
Fixes #142. ListOrders JOINs OrderItems, so an order with N items comes back N times and
OFFSET/FETCH pages over item rows, not orders.
## What Changes
Aggregate totals per order (CROSS APPLY) before paging; deterministic ORDER BY PlacedAt DESC, Id.
No migration.
```

**specs/order-listing/spec.md** (the delta):

```markdown
## MODIFIED Requirements

### Requirement: List customer orders
The system SHALL return a customer's orders newest first, paged by order (not by line item),
each order appearing exactly once with Total = Σ(Quantity × UnitPrice).

#### Scenario: Order with multiple items
- **WHEN** a customer has one order with items (2 × 10.00) and (1 × 5.00)
- **THEN** the list contains that order exactly once with Total 25.00

#### Scenario: Page size counts orders
- **WHEN** a customer has 3 orders with 4 items each and requests Take=2
- **THEN** exactly 2 distinct orders are returned
```

Under `MODIFIED`, paste the **whole** requirement block with its scenarios, as it should read after the change. Archive replaces the requirement by its header name, so keep the header text exactly as it is in the living spec. (The docs I read show only the `ADDED` syntax; the `MODIFIED` rules here come from earlier OpenSpec versions. Run `openspec validate --strict` to confirm.)

**tasks.md**

```markdown
- [ ] 1.1 Regression_142_order_with_multiple_items_listed_once_with_correct_total (must fail on main)
- [ ] 1.2 Regression_142_page_size_counts_orders (must fail on main)
- [ ] 2.1 Rewrite ListOrders SQL with CROSS APPLY aggregate + ORDER BY PlacedAt DESC, Id
- [ ] 2.2 dotnet test full suite
```

### Apply, verify, archive

```
> /openspec-apply-change fix-order-listing-duplicates
> Show me that the 1.x tests failed before the fix and pass now.
```

Regression test first. It must **fail on main**:

```csharp
[Fact]
public async Task Regression_142_order_with_multiple_items_listed_once_with_correct_total()
{
    var customer = await Seed.Customer(_db);
    await Seed.Order(_db, customer, items: [(qty: 2, price: 10m), (qty: 1, price: 5m)]);

    var page = await _handler.Handle(new ListOrdersQuery(customer, Skip: 0, Take: 10), default);

    page.Should().ContainSingle().Which.Total.Should().Be(25m);
}
```

The fix aggregates before paginating:

```csharp
const string Sql = """
    SELECT o.Id, o.PlacedAt, o.Status, t.Total
    FROM dbo.Orders o
    CROSS APPLY (SELECT SUM(oi.Quantity * oi.UnitPrice) AS Total
                 FROM dbo.OrderItems oi WHERE oi.OrderId = o.Id) t
    WHERE o.CustomerId = @CustomerId
    ORDER BY o.PlacedAt DESC, o.Id
    OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;
    """;
```

Adding `o.Id` to the `ORDER BY` makes paging deterministic. If you need item detail too, use `QueryMultipleAsync` (orders page + items `WHERE OrderId IN @Ids`), or Dapper multi-mapping with a dictionary to de-duplicate.

```powershell
dotnet test --filter "FullyQualifiedName~Regression_142"
openspec validate fix-order-listing-duplicates --strict
git commit -am "fix(orders): aggregate totals before paging (#142)"
# after merge:
openspec archive fix-order-listing-duplicates --yes
```

The living `order-listing` spec now contains the "exactly once / paged by order" guarantee. The next person, or the next agent, who touches that query sees it as a requirement.

**Trivial fixes** (a typo, a null check that doesn't change specified behavior): skip the delta with `skip_specs: true` in the change's `.openspec.yaml`, or `openspec archive <name> --skip-specs`. Or skip OpenSpec altogether.

## 5. Day-to-day cheat sheet

| Goal | Command |
|---|---|
| See in-flight work | `openspec list` / `openspec list --specs` |
| Inspect one change | `openspec show <change> --deltas-only` |
| CI gate on PRs | `openspec validate --all --strict --no-interactive` (exit code 1 on failure) |
| Progress | `openspec status --change <change>` |
| Merge specs without archiving | `/openspec-sync-specs` |
| After upgrading OpenSpec | `openspec update` (regenerates skills and prompts) |

A suggested CI step (GitHub Actions):

```yaml
- run: npm i -g @fission-ai/openspec@latest
- run: openspec validate --all --strict --no-interactive
- run: dotnet test
```

## 6. Gotchas

- **Command naming varies by version:** the docs use `/opsx:propose` as the canonical form, Copilot IDE uses `/opsx-propose`, and 2.x skills are `/openspec-propose`. Run `/` in Copilot CLI to see what's actually installed.
- I couldn't confirm the exact `MODIFIED`/`REMOVED`/`RENAMED` delta syntax in the current docs (see above). `validate --strict` will tell you.
- **Name changes after the capability** (`fix-order-listing-duplicates`), not after the ticket. That makes the archive readable.
- **Keep `design.md` honest about SQL.** Reviewers approve the query in the design before Copilot writes it. This is the main quality lever for Dapper code.

None of these commands have been run yet; they come from the docs, not a tested repo.

Sources:
- [Fission-AI/OpenSpec (GitHub)](https://github.com/Fission-AI/OpenSpec)
- [OpenSpec README](https://raw.githubusercontent.com/Fission-AI/OpenSpec/HEAD/README.md)
- [OPSX workflow docs](https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/opsx.md)
- [OpenSpec CLI reference](https://raw.githubusercontent.com/Fission-AI/OpenSpec/main/docs/cli.md)
- [OpenSpec: How Commands Work](https://openspec.dev/docs/how-commands-work)
- [OpenSpec developer workflow (community)](https://adheepgeorge.github.io/knowledge-base/docs/open-spec/developer-workflow-with-open-spec)
- [DEV: Spec-driven development with OpenSpec](https://dev.to/mousius/spec-driven-development-with-openspec-1fmb)
- [Jama Software: OpenSpec guide](https://www.jamasoftware.com/blog/openspec-guide/)
- [openspec-for-copilot](https://github.com/atman-33/openspec-for-copilot)
- [GitHub Blog: Copilot CLI slash commands cheat sheet](https://github.blog/ai-and-ml/github-copilot/a-cheat-sheet-to-slash-commands-in-github-copilot-cli/)
- [Copilot CLI: Add custom instructions](https://docs.github.com/en/copilot/how-tos/copilot-cli/customize-copilot/add-custom-instructions)