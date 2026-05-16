/**
 * Contact data access for Customer 360 overview queries.
 */
public inherited sharing class ContactSelector {
    /**
     * Returns contacts for an account ordered by most recently modified.
     *
     * @param accountId Parent Account Id.
     * @param rowLimit Maximum rows to return (capped at 25).
     * @return Contact list for the account.
     */
    public static List<Contact> selectByAccountId(Id accountId, Integer rowLimit) {
        if (accountId == null) {
            return new List<Contact>();
        }

        Integer effectiveLimit = rowLimit == null
            ? Customer360Constants.MAX_CONTACTS
            : Math.min(rowLimit, Customer360Constants.MAX_CONTACTS);

        return [
            SELECT
                Id,
                Name,
                Title,
                Email,
                Phone,
                Department,
                LastModifiedDate
            FROM Contact
            WHERE AccountId = :accountId
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT :effectiveLimit
        ];
    }
}
