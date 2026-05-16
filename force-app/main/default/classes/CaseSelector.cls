/**
 * Case data access for Customer 360 overview queries.
 */
public inherited sharing class CaseSelector {
    /**
     * Returns open cases for an account (max 25).
     *
     * @param accountId Parent Account Id.
     * @return Open cases ordered by CreatedDate descending.
     */
    public static List<Case> selectOpenByAccountId(Id accountId) {
        if (accountId == null) {
            return new List<Case>();
        }

        return [
            SELECT
                Id,
                CaseNumber,
                Subject,
                Status,
                Priority,
                Origin,
                CreatedDate,
                ClosedDate,
                IsClosed,
                Owner.Name
            FROM Case
            WHERE AccountId = :accountId AND IsClosed = false
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT :Customer360Constants.MAX_OPEN_CASES
        ];
    }

    /**
     * Returns recently closed cases for an account (last 180 days, max 10).
     *
     * @param accountId Parent Account Id.
     * @return Recently closed cases ordered by ClosedDate descending.
     */
    public static List<Case> selectRecentClosedByAccountId(Id accountId) {
        if (accountId == null) {
            return new List<Case>();
        }

        return [
            SELECT
                Id,
                CaseNumber,
                Subject,
                Status,
                Priority,
                Origin,
                CreatedDate,
                ClosedDate,
                IsClosed,
                Owner.Name
            FROM Case
            WHERE
                AccountId = :accountId
                AND IsClosed = true
                AND ClosedDate = LAST_N_DAYS:180
            WITH USER_MODE
            ORDER BY ClosedDate DESC
            LIMIT :Customer360Constants.MAX_RECENT_CLOSED_CASES
        ];
    }
}
