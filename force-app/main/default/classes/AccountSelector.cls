/**
 * Account data access for Customer 360 and related MCP tools.
 * Supports exact and fuzzy name resolution with LIKE wildcard sanitization.
 */
public inherited sharing class AccountSelector {
    /**
     * Resolves an account by name using exact match first, then partial LIKE match.
     *
     * @param accountName Account name from the agent or user (not a Salesforce Id).
     * @return Resolution payload with account, match metadata, and not-found message.
     */
    public static AccountResolution resolveByName(String accountName) {
        AccountResolution resolution = new AccountResolution();
        resolution.accountFound = false;

        if (String.isBlank(accountName)) {
            resolution.message = 'Account name is required.';
            return resolution;
        }

        String trimmedName = accountName.trim();

        List<Account> exactMatches = [
            SELECT Id, Name
            FROM Account
            WHERE Name = :trimmedName
            WITH USER_MODE
            LIMIT 1
        ];

        if (!exactMatches.isEmpty()) {
            resolution.accountFound = true;
            resolution.matchType = Customer360Constants.MATCH_TYPE_EXACT;
            resolution.account = exactMatches[0];
            return resolution;
        }

        String fuzzyPattern = '%' + sanitizeLikeInput(trimmedName) + '%';
        List<Account> partialMatches = [
            SELECT Id, Name
            FROM Account
            WHERE Name LIKE :fuzzyPattern
            WITH USER_MODE
            LIMIT 1
        ];

        if (!partialMatches.isEmpty()) {
            resolution.accountFound = true;
            resolution.matchType = Customer360Constants.MATCH_TYPE_PARTIAL;
            resolution.account = partialMatches[0];
            return resolution;
        }

        resolution.message = 'No account found matching: ' + trimmedName;
        return resolution;
    }

    /**
     * Loads firmographic and ownership fields for a Customer 360 overview.
     *
     * @param accountId Salesforce Account Id.
     * @return Account row with overview fields, or null when not accessible.
     */
    public static Account selectByIdForOverview(Id accountId) {
        if (accountId == null) {
            return null;
        }

        List<Account> accounts = [
            SELECT
                Id,
                Name,
                Type,
                Industry,
                AnnualRevenue,
                NumberOfEmployees,
                BillingCity,
                BillingState,
                BillingCountry,
                Phone,
                Website,
                Rating,
                Owner.Name,
                LastActivityDate,
                CreatedDate
            FROM Account
            WHERE Id = :accountId
            WITH USER_MODE
            LIMIT 1
        ];
        return accounts.isEmpty() ? null : accounts[0];
    }

    /**
     * Removes LIKE wildcard characters from user-provided account names.
     *
     * @param value Raw account name input.
     * @return Sanitized value safe for bind-variable LIKE patterns.
     */
    private static String sanitizeLikeInput(String value) {
        if (String.isBlank(value)) {
            return value;
        }
        return value.replace('\\', '')
            .replace('%', '')
            .replace('_', '');
    }

    /**
     * Result of account name resolution for invocable services.
     */
    public class AccountResolution {
        public Boolean accountFound;
        public String matchType;
        public String message;
        public Account account;
    }
}
