# Note history access

In secure subscription builds, recent history is a basic feature:

| Access | Available tools |
| --- | --- |
| Free | Choose and delete the latest 7 notes |
| Monthly or yearly Pro | Full history, text search, and favourites |
| Rewarded unlock | Pro history tools for one watermark editing session |

The existing `PremiumFeature.savedTemplates` gate controls the advanced tools.
The source default remains free-launch mode, which includes all tools through
`PremiumPolicy`. Release subscription settings and product IDs are unchanged.

Rewarded access uses the existing earned-reward flow: 2 completed ads, available
when the existing market check confirms India. Skipped or unavailable ads do
not grant access. The earned unlock is consumed when the editor grants session
access; closing the editor ends that session. Monthly and yearly subscriptions
both use the existing verified Pro entitlement.

All notes remain in local storage, including notes outside the free recent
list. Membership expiry hides advanced tools without deleting older history
or favourites. Reapplying a note moves it to the top and retains its ID and
favourite status. Changing a favourite does not change recency.

History text contains only the extra-note field for new notes. All lines are
preserved; existing stored histories are kept without guessing which line was
a location. Selection fills the editor; Apply saves the note and updates the
watermark. Closing the editor cancels that text selection. History deletion
requires confirmation and does not clear the currently applied watermark.

Regression coverage: `saved_notes_provider_test.dart`,
`note_history_section_test.dart`, and `note_input_sheet_test.dart`.
