# Mail Item Log

Mail Item Log is a World of Warcraft 1.12 addon that records sent mail attachments, tracks inbox items across your characters, and shares saved inbox lists with friends after approval.

## Installation

1. Extract the release ZIP. If you downloaded the repository as a ZIP instead, rename the extracted folder to `MailItemLog`.
2. Place that folder in `Interface/AddOns`. The game should find `Interface/AddOns/MailItemLog/MailItemLog.toc`.
3. Enable **Mail Item Log** on the character selection screen, then log in.
4. Click the minimap icon or enter `/maillog` to open the window. Drag the minimap icon to move it.

The addon targets WoW 1.12 clients (`Interface: 11200`). Compatibility with third-party bulk-mail addons may vary.

## Tabs

Hover over an item name or icon to see its native game tooltip. The current character's Bags and open Inbox use the actual bag slot or mail attachment where available. Historical and remote items use the native item-link tooltip. If no link is available, MIL tries a cached item-name lookup; if that fails, it shows the item name. Cached lookups can omit individual enchant or other instance data. Shared Inbox can transmit links between compatible versions.


Use **Open on** to choose which tab appears each time you open the window. Choose **Last used tab** (the default), **Sent Items**, **Inbox Items**, **Shared Inbox**, or **RTS**. The setting and last used tab are saved across sessions.

| Tab | What it shows |
| --- | --- |
| **Sent Items** | Attachments from successful sends recorded since installation, with timestamp, quantity, sender, and recipient. |
| **Inbox Items** | The latest saved attachment list for each character on the same account. Open a mailbox to refresh that character's list. Individual messages can stay unopened. |
| **Shared Inbox** | A friend's saved inbox attachment list after they approve your request. The tab shows whose inbox you are viewing and when it was last checked. |
| **RTS** | Return settings and the current character's sent RTS history. |

The lists display 12 entries per page. Click a column heading to sort, or click it again to reverse the order. **Item**, **From**, and **To** accept case-insensitive partial matches. Enter values in multiple fields to combine filters, or click **Clear filters** to reset the current tab. On the inbox tabs, **To** is the mailbox owner.

Item icons and quality colors appear when the client provides them. Existing sent records still display their original text. Reopen a mailbox to refresh saved inbox items. Shared Inbox includes icons and quality colors when both players use v0.6.2 or later.

Inbox updates are processed in small batches. The saved list refreshes after the scan completes.

Use **Clear All** in **Inbox Items** to clear the saved inbox lists for all your characters. Open each character's mailbox to rebuild its list.

## Sharing an inbox

1. Both players must be online, have each other on their friends lists, and run Mail Item Log with the same sharing protocol. Versions 0.4.0 through 0.7.0 use the same protocol.
2. In **Shared Inbox**, click a friend and select **Yes** at the **Send Request?** prompt.
3. Your friend can select **Approve** or **Decline** in a small notification. They can drag that notification to reposition it for future requests.
4. After approval, the addon sends the friend's last saved attachment list through in-game whispers. If they have no saved inbox, they need to open a mailbox before you request it again.

## RTS mail

Use a subject starting with `RTS` for mail that should be returned. Suffixes such as `RTS [1/3]` are supported.

**Auto-return RTS** in the **RTS** tab is on by default. When the inbox loads, the addon returns eligible RTS mail to its sender without reading its body. Already-returned and C.O.D. mail are skipped. If the client omits the returned flag, the addon also skips exact matches to RTS mail it recorded you sending in the last 30 days. This check uses the other character, full subject, attachment name and quantity, and attached money. To return matching mail on demand, click **Return RTS** below the Inbox title, including when auto-return is off.

The **RTS** tab lists RTS mail sent by the current character over the last 30 days. **Returned** means a matching message was observed after opening the mailbox. **Not seen yet** means the addon has not observed a match. Mail with identical details can only be matched by count. When upgrading, each unique RTS send remembered by v0.5.2 is imported once.

**Record in Sent Items** is on by default. Turn it off to omit future RTS sends from the general attachment log. The RTS history and return tracking still run.

Use `/milrtstime` to toggle RTS timing for the current session. After a batch, chat shows the time from opening the mailbox to the first return request, the total batch duration, the last 12 attempts, confirmation time, elapsed scan span and frame count, and any backoff. During a return batch, the addon reads only RTS attachment details. It refreshes the saved display list after the batch.

## Data retention

The addon removes sent records 30 days after sending and saved inbox snapshots 30 days after their last refresh. This cleanup affects only the addon's records. The game's mail and attachments remain in the mailbox according to the game's own expiration rules.

See [CHANGELOG.md](CHANGELOG.md) for release history and [LICENSE](LICENSE) for the MIT license.

## My Characters

**My Characters requires Nampower.** Use a version that provides `ImportFile` and `ExportFile`, and launch the game with Nampower enabled.

**My Characters** displays records from characters on the same realm across accounts using the same client folder. Open a carried bag outside combat to record all carried bags and money. Opening a mailbox records the loaded inbox. **Changes** keeps the latest 200 item or coin changes per character, with timestamps. The first bag scan establishes a baseline.

My Characters displays the inbox count against the target server's 100-mail limit. It uses the total reported by the client when available, or the loaded count otherwise. The shared file is local to the client installation.

## SENDTO forwarding

On the character receiving the requests, open the **Transfer** tab and add
your sender and recipient characters in the **Allowed characters** window.
**Allow all friends** adds the current friend list (including offline entries)
to the same allowlist for both senders and recipients. **Allow everyone**
bypasses both name checks when enabled (off by default). Any sender can then
request forwarding to any recipient, subject to the usual mail checks. Click
**Auto-forward: Off** to turn forwarding on for this character.
The feature is off by default. The equivalent slash commands
(`/milsendto allow Name` and `/milsendto on`) are still available.
Send a mail with subject `SENDTO RecipientName` and open the forwarding
character's mailbox. Numeric suffixes added by bulk mail addons are accepted,
including `SENDTO RecipientName (2) [1/3]` and multiple consecutive suffixes.
Both parentheses and brackets support a number or a fraction. Use a different
body or numbered subject for each request. Requests with
the same sender, subject, and body are treated as duplicates.

The new mail uses the original body and the subject `Forwarded mail`.
Mail containing gold or COD is skipped. Attachments require item links
on both sides and an unambiguous increase in a single bag stack.
The addon checks the full link and quantity before sending.
Leave the cursor and the outgoing draft empty before opening the mailbox.

If receipt is rejected and the attachment is still in the inbox, reopen the
mailbox to try again. If sending fails and the original draft is still
verifiable in the open mailbox, `/milsendto retry` retries it.
After closing the mailbox or losing confirmation, use `/milsendto` to
check the pending status. Inspect the mailbox, bags and destination manually.
Once handled, `/milsendto resolve` clears the pending entry without resending.
Use `/milsendto off` to disable forwarding.

The Transfer tab lists pending requests and the latest 100 failures. The
**Successful transfers** window lists the latest 100 confirmed sends. History
is recorded from version 0.8.18 onward.

## Inbox-full alerts

MIL joins the dedicated `MILInboxAlerts` chat channel when you log in.
When a send fails with an explicit recipient mailbox-full message, MIL
publishes the character name and report time. Online MIL clients on the
same reachable channel can display a notice for their current character
or a character in My Characters. Drag the notice to move it. Its position
is saved, and notices are deferred until combat ends. The card closes after
ten visible seconds, while the main window title displays the warning until
the mailbox is confirmed clear. Multiple warnings rotate every four seconds.
The minimap icon flashes while any own-character inbox-full alert is active,
with flashing paused in combat.
Alerts are advisory and do not include
mail subjects, item information or bodies.

Relay reports expire after 24 hours. Each client keeps at most 100 third-party
records per realm, plus unresolved alerts and clearance records for its own characters. Reports are shared via Nampower's local file APIs when available.
At login MIL queries only names belonging to the client. Relays respond
only to these queries, wait a randomized delay, suppress redundant replies,
and send at most one relay response per 10 seconds. Ordinary outbound
packets are spaced at least two seconds apart. Repeat full reports for
the same character are suppressed for 30 seconds. A fresh report can show
a new card. Use `/milalerts` to replay active warnings locally. A mailbox update below the 100-mail cap clears the report immediately.
The server total is used when available, otherwise the client-reported count is used.

A client with the report must be online at the time of the query for an
offline recipient to receive a relayed report. Channel availability and
the server's exact error messages depend on the client and server.

## Interface assets

The interface uses bundled Inter fonts, licensed under the SIL Open Font
License 1.1 (see Media/Inter-LICENSE.txt), and original flat UI textures.
