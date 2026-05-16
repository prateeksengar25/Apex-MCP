/**
 * Opportunity data access for Customer 360 overview queries.
 */
public inherited sharing class OpportunitySelector {
    /**
     * Returns open opportunities and recently closed opportunities for overview bucketing.
     * Includes open rows plus closed rows with CloseDate in the last 730 days.
     *
     * @param accountId Parent Account Id.
     * @return Opportunity rows for service-layer bucketing (max 100).
     */
    public static List<Opportunity> selectByAccountIdForOverview(Id accountId) {
        if (accountId == null) {
            return new List<Opportunity>();
        }

        return [
            SELECT
                Id,
                Name,
                Amount,
                StageName,
                Probability,
                CloseDate,
                IsClosed,
                IsWon,
                Owner.Name
            FROM Opportunity
            WHERE
                AccountId = :accountId
                AND (IsClosed = false OR CloseDate = LAST_N_DAYS:730)
            WITH USER_MODE
            ORDER BY Amount DESC NULLS LAST
            LIMIT :Customer360Constants.MAX_OPPORTUNITIES
        ];
    }
}
