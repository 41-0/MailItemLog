# Changelog

## 0.9.2

- Restored the native WoW button appearance for Return RTS in the mailbox.

## 0.9.1

- Used live native bag and inbox tooltips when available, with cached item-link fallback for historical records.

## 0.9.0

- Redesigned the main window, tabs, tables, filters, dialogs and notices with a dark slate and teal theme.
- Bundled Inter fonts and original UI state textures.

## 0.8.28

- Allowed the main window to be dragged beyond the screen edges.

## 0.8.27

- Cleared inbox-full warnings immediately on inbox updates below the 100-mail cap, including clients returning a single count.

## 0.8.26

- Flashed the minimap icon for unresolved inbox-full alerts, pausing in combat.

## 0.8.25

- Re-arm inbox-full cards for fresh reports and allow replaying active warnings with /milalerts.
- Separated notification refresh from network maintenance and shortened repeated-report suppression.

## 0.8.24

- Dismissed inbox-full cards after ten visible seconds and kept title-bar warnings until the mailbox is confirmed clear.

## 0.8.23

- Made inbox-full notices draggable with a saved position and deferred them during combat.

## 0.8.22

- Added inbox-full alerts for online characters and bounded, on-demand relay through a dedicated chat channel.

## 0.8.21

- Added an optional Allow everyone toggle for SENDTO forwarding.

## 0.8.20

- Recognize consecutive numeric SENDTO subject suffixes from bulk mail addons.

## 0.8.19

- Kept Transfer button feedback in the interface, with a chat summary for bulk friend authorization.

## 0.8.18

- Added pending and failed transfer lists, separate allowed and successful transfer windows, and bulk friend authorization.

## 0.8.17

- Added a Transfer tab for auto-forwarding and allowed characters.
- Moved the Open on selector to the title row.

## 0.8.16

- Added opt-in SENDTO mail forwarding with a character allowlist, attachment checks, and manual recovery.

## 0.8.15

- Kept the minimap icon inside the screen when dragging or restoring its saved position.

## 0.8.14

- Restored saved minimap icon positions through a screen-relative anchor independent of minimap scale.

## 0.8.13

- Restored MinimapButtonBag discovery and removed drag bounds based on UIParent size.

## 0.8.12

- Made the minimap icon freely draggable and saved its position relative to the screen.

## 0.8.11

- Aligned My Characters view buttons and Inbox Clear All with their last column headers.

## 0.8.10

- Moved Inbox Clear All to the right edge of the status row.

## 0.8.9

- Replaced the My Characters view toggle with Bags, Inbox, and Changes buttons beside the recording status.

## 0.8.8

- Removed third-party tooltip integrations and their diagnostic command.

## 0.8.7

- Recover missing tooltip links from the client item cache and add optional tooltip diagnostics.

## 0.8.6

- Fixed a hover error when the client still uses an older addon load list.

## 0.8.5

- Added optional item-tooltip integration with EnhTooltip, QuestItem, and SellValue.

## 0.8.4

- Added item tooltips to all tabs with backward-compatible link sharing.

## 0.8.3

- Show the 100-mail limit in My Characters.

## 0.8.2

- Added a scrollable character sidebar to My Characters.

## 0.8.1

- Keep existing tabs and mailbox functions working if the My Characters module is missing from the client load list.

## 0.8.0

- Added My Characters with shared local bag, money and inbox snapshots and timestamped bag changes.

## 0.7.10

- Moved the Return RTS button up by 7 UI units.

## 0.7.9

- Moved the Return RTS button down by one button height.

## 0.7.8

- Added mailbox-open and manual-button startup timings to `/milrtstime`.

## 0.7.7

- Keep the fast RTS interval when the inbox confirms a return despite a mail failure notification. Use backoff when a return remains unconfirmed and needs a retry.

## 0.7.6

- Skip unrelated attachment reads and defer saved inbox display updates during RTS batches.
- Added optional batch timing via `/milrtstime`.

## 0.7.5

- Send the next RTS return as soon as the previous one is confirmed and the short minimum interval has elapsed. Use the longer interval for the rest of the batch if a mail failure is reported.

## 0.7.4

- Verify the inbox after a mail failure event before stopping an RTS batch. Retry an explicitly failed return once if the same mail is still eligible.
- Leave a longer interval between RTS requests.

## 0.7.3

- Request one mailbox refresh if a return has yet to appear in the cached inbox.
- Allow batch confirmation when an unrelated RTS message has uncached details, and report why a batch stops.

## 0.7.2

- Continue RTS batches after each returned message is confirmed, even if an inbox update event is missing or another RTS message arrives in the meantime.

## 0.7.1

- Stop a failing mailbox scan and report the original error once in chat. Reopening the mailbox allows another scan.
- Guard the frame update against missing elapsed time.

## 0.7.0

- Split the GUI and each mail feature into separate Lua files.
- Coalesced mailbox updates and spread inbox reads and RTS history checks across frames.
- Revalidated RTS return candidates before use and canceled pending scans when the mailbox closes.

## 0.6.3

- Added a Clear All button for saved inbox lists.

## 0.6.2

- Added item icons and quality-colored names to all four tabs.
- Added optional item appearance data to inbox sharing, with support for older clients of the addon.

## 0.6.1

- Added a short RTS usage guide beside the settings.

## 0.6.0

- Added the RTS tab with sent RTS history and mailbox-observed return status.
- Moved the auto-return control into the RTS tab and added a separate Sent Items logging toggle.

## 0.5.2

- Added sent-mail matching as a fallback when the client does not identify returned RTS mail.
- Restored the standard minimap button parent and hit rectangle.

## 0.5.1

- Removed batch sending and moved the automatic RTS return setting to the main window.
- Accepted RTS subjects with suffixes such as `RTS [1/3]`.
- Moved Return RTS below the inbox title and adjusted the minimap button hit area.

## 0.5.0

- Added the RTS Mail tab for sending selected bag stacks in a batch.
- Added optional automatic RTS returns, enabled by default, and a manual Return RTS button on the mailbox inbox.

## 0.4.4

- Added a saved opening-tab setting with a choice of any tab or the last used tab.

## 0.4.3

- Moved the approval prompt inward from the lower-right corner of the screen.
- Made the approval prompt draggable and saved its position across sessions.

## 0.4.2

- Narrowed the approval prompt to reduce empty space to the right.

## 0.4.1

- Made the approval prompt height adapt to the message and moved the buttons directly below it.

## 0.4.0

- Added acknowledgments and retries for shared inbox transfers. Both players must use the updated sharing protocol.
- Added a mailbox owner heading and status messages for empty, filtered, and incomplete shared inboxes.
- Added a title to the approval prompt, removed the trailing question from its message, and enlarged the main window.

## 0.3.0

- Enabled column sorting on all three tabs.
- Added separate item, sender, and recipient filters for each tab.
- Displayed the mailbox owner in the recipient column on inbox tabs.

## 0.2.0

- Added a draggable minimap button with a saved position.
- Added the Shared Inbox tab with a scrollable online friends list, request confirmation, and recipient approval.

## 0.1.0

- Added sent attachment logging and per-character inbox snapshots.
- Added paginated lists, sortable sent history, and automatic 30-day retention.
