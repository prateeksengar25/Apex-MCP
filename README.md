# Apex Headless MCP — Customer 360

Salesforce DX project (`apex-headless`) that exposes **Customer 360 account insight** to AI agents through **Salesforce Hosted MCP**. A single invocable Apex action aggregates firmographics, contacts, events, opportunities, and cases into structured JSON optimized for agent reasoning.

The implementation follows an enterprise layering pattern: **all SOQL lives in selector classes**; `Customer360OverviewService` orchestrates resolution, bucketing, summaries, and flags.

## What the MCP tool does

| Input | Output |
|-------|--------|
| Account name (partial match supported) | Structured overview: account profile, contacts, events, opportunity buckets (Closed Won / Open / Closed Lost), open and recently closed cases, engagement level, flags, and a narrative summary |

**Invocable action:** `Get Customer 360 Overview` (`Customer360OverviewService.getCustomer360Overview`)

**Recommended MCP tool name:** `getCustomer360Overview`

**Recommended custom MCP server API name:** `Customer360Overview` (no underscores — required for Hosted MCP URLs)

## Prerequisites

- **Salesforce org** with Hosted MCP enabled (Developer Edition works for learning; production typically requires Enterprise Edition or above — confirm for your org).
- **Salesforce CLI** (`sf`). Install from [Salesforce CLI](https://developer.salesforce.com/tools/sfdxcli).
- **Permissions** to deploy Apex and configure External Client Apps / Custom MCP Servers (System Administrator or equivalent).
- **MCP client** (optional for development): Cursor, Claude, ChatGPT, Postman, or another MCP-compatible client.

Authorize your target org:

```bash
sf org login web --alias my-org --set-default
```

## Deploy Apex

Deploy all classes under `force-app`:

```bash
sf project deploy start --source-dir force-app --target-org my-org
```

Replace `my-org` with your org alias.

## Register the Hosted MCP tool

After deployment:

1. In **Setup**, create a **Custom MCP Server** (API name `Customer360Overview`).
2. Add a tool mapped to the invocable action **Get Customer 360 Overview**.
3. Set **Tool Name** to `getCustomer360Overview`.
4. Activate the server and create an **External Client App** with `mcp_api` scope (Connected Apps are not supported for Hosted MCP).
5. Connect your MCP client using the server URL and OAuth Client ID from **Authentication Details**.

Step-by-step instructions, architecture diagrams, client connection examples, and sample prompts are in:

`docs/salesforce-headless-mcp-apex-guide.md`

## Project layout

| Component | Type | Purpose |
|-----------|------|---------|
| `Customer360OverviewService` | Apex (`global`, `@InvocableMethod`) | MCP/Flow/Agent entry point; builds structured Customer 360 response |
| `Customer360Constants` | Apex | Shared limits, date windows, and label constants |
| `AccountSelector` | Apex | Account lookup (exact/partial name) and overview query |
| `ContactSelector` | Apex | Contacts for an account |
| `EventSelector` | Apex | Events related to an account |
| `OpportunitySelector` | Apex | Opportunities for overview bucketing |
| `CaseSelector` | Apex | Open and recently closed cases |
| `config/project-scratch-def.json` | Scratch definition | Agent Platform / Einstein features for scratch orgs (optional) |

Source API version: **66.0** (see `sfdx-project.json`).

## Sample Agentforce artifacts (optional)

This repo also includes the **Local Info Agent** sample from the Agentforce DX template (`Local_Info_Agent.agent`, `Get_Event_Info` prompt template, `Get_Resort_Hours` flow, and related permission sets). That sample references Apex classes (`CheckWeather`, `CurrentDate`, `WeatherService`) that are **not** included in this project — deploy or remove those references before using the agent in live mode.

Path to the agent script:

`force-app/main/default/aiAuthoringBundles/Local_Info_Agent/Local_Info_Agent.agent`

## Scratch orgs (optional)

Create an Agentforce-ready scratch org from the included definition (requires an authorized Dev Hub):

```bash
sf org create scratch --definition-file config/project-scratch-def.json --alias AgentScratchOrg --set-default --target-dev-hub DevHub
```

## Formatting

```bash
npm install
npm run prettier:verify
npm run prettier
```

## Further reading

- [Expose Custom Apex as a Hosted MCP Tool (Salesforce Developers Blog, May 2026)](https://developer.salesforce.com/blogs/2026/05/expose-custom-apex-as-a-hosted-mcp-tool-for-agents)
- [Hosted MCP Servers Developer Guide](https://developer.salesforce.com/docs/platform/hosted-mcp-servers/guide/hosted-mcp-servers-overview.html)
- [Salesforce Hosted MCP Servers GA (April 2026)](https://developer.salesforce.com/blogs/2026/04/salesforce-hosted-mcp-servers-are-now-generally-available)
- [Salesforce DX Project Configuration](https://developer.salesforce.com/docs/atlas.en-us.sfdx_dev.meta/sfdx_dev/sfdx_dev_ws_config.htm)
- [Salesforce CLI Command Reference](https://developer.salesforce.com/docs/atlas.en-us.sfdx_cli_reference.meta/sfdx_cli_reference/cli_reference.htm)
