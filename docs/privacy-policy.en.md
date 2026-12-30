# KuzuKey Privacy Policy

Last updated: December 30, 2026

[日本語](privacy-policy.md)

This policy explains the information handled by KuzuKey (the "App"), a Japanese keyboard app for iPhone and iPad. The App is operated by [1llum1n4t1s](https://github.com/1llum1n4t1s). If this translation differs from the Japanese version, the Japanese version prevails.

## Summary

The App does not send the text you type, the content you copy, your contacts, or your usage to anyone. Only if you start syncing the user dictionary, the words you registered, and, if you choose to include them, the words in your iOS user dictionary and the names in your contacts, are saved in a folder you choose or in your own Google Drive. Conversion runs on your device. There are no ads, no analytics services, and no tracking.

## Information handled on your device

Except for "User dictionary sync" below, the following information is used only on your device, to provide the features of the App and its keyboard. The operator does not receive it.

| Information | Purpose | Storage |
| --- | --- | --- |
| Text being typed and the text around the cursor | Kana-kanji conversion, predictions, and emoji suggestions. On supported devices, emoji suggestions may use Apple's on-device language model | Not stored |
| What the keyboard learns from the conversions you confirm | Ordering of conversion candidates | Stored. You can turn it off or reset it in the settings |
| User dictionary, settings, and themes (including photos you choose) | Conversion and appearance | Stored. You can edit or delete them in the App |
| Emoji, symbols, and kaomoji you use often, and the skin tones you choose | Order and appearance of the lists | Stored |
| Words that iOS provides to keyboards (such as your text replacements and the first and last names in your contacts) | Conversion candidates. Not used if you turn off "Also use the iOS user dictionary" in the "Dictionaries" tab (on by default). Also used for syncing if you turn on "iOS User Dictionary" in "Sync with Other Devices" | If you turn on the sync option, the list and a sync record are stored on your device. When you turn it off, the list is removed, but records of deleted words remain |
| Names and organization names in your contacts, with their phonetic readings | Conversion candidates. Also used for syncing if you turn on "Contact Names" in "Sync with Other Devices". The App reads your contacts directly only when you turn on one of these settings and allow access to contacts (conversion candidates also need full access) | Stored on your device as a sync record if you turn on the sync option. Records of deleted words remain after you turn it off |
| Copied text | Copy history of the keyboard. Used only when you turn on the setting and allow full access. In the App itself, copied text is read when you use a paste button | Only the copy history is stored. It is deleted when you turn the setting off |

If you confirm a word from iOS or a name from your contacts as a conversion candidate, the keyboard learns it like any other word.

## User dictionary sync

If you choose a folder or Google Drive in "Sync with Other Devices" in the "Dictionaries" tab, the App saves the contents of your user dictionary to a file there and reads the files saved by your other devices. This is off by default.

- The saved information is: the words you registered, their readings, their types (such as personal or place names), comments added on other devices, the time of each change, deleted words and their readings, a random device number created by the App, the kind of device (iPhone or iPad), and the version of the App. It does not include the text you type or what the keyboard learns.
- If you turn on "iOS User Dictionary" or "Contact Names" under "Also Sync", those words, personal names, and company names, with their readings, are saved too. Both are off by default. The iOS user dictionary includes the contact names that iOS adds. The App does not read phone numbers, email addresses, or postal addresses. When you turn an option off, the words are removed from the user dictionaries on your other devices, but remain in the file as records of deleted words.
- The App does not encrypt the contents of the files. If you choose a cloud storage folder, that service sends the files to its servers and stores them. The policy of the service you choose applies.
- The operator does not receive these files.
- Once you start syncing, deleted words and their readings, and comments added on other devices, also stay on your device as a sync record. The record stays after you stop syncing, and is removed when you delete the App.
- The files in the folder or in Google Drive remain after you stop syncing or delete the App. If you no longer need them, delete the "KuzuKey" folder in the folder you chose, or the "KuzuKey Sync" folder in Google Drive (it may be named "KuzuKey" if you synced with an earlier version).

### If you use Google Drive

The App communicates directly with Google only if you choose "Start Syncing with Google Drive" and sign in.

- The App asks only for permission to read and write files that it created. It cannot see any other files in your Google Drive.
- The App saves the sync files described above to your own Google Drive and reads them. The connection is encrypted. The [Google Privacy Policy](https://policies.google.com/privacy) applies to the saved files.
- To show which account is in use, the App receives your email address from Google and stores it on your device.
- The permission is stored in the keychain on your device. The App never receives your password.
- The operator does not receive the files, your email address, or the permission. They are not used for ads or analytics, and are not passed to third parties.
- When you stop syncing, your email address and the permission are deleted from your device. You can revoke the permission itself in your [Google Account settings](https://myaccount.google.com/connections). Revoking it also stops syncing on your other devices that use the same account.

The App's use of information received from Google APIs adheres to the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy), including the Limited Use requirements.

## Full access

You can type and convert text without full access. Full access is needed for key haptics, the copy history, using contact names for conversion, and syncing the iOS user dictionary. The keyboard does not send information anywhere even when full access is allowed.

## Deleting stored information

Deleting the App also deletes the information it stored on your device. Files saved for syncing in a folder or in Google Drive remain. The Google Drive permission may stay in the keychain on your device, so stop syncing first. If you back up your device, the backup may include the stored information. Backups are handled according to your Apple settings.

## Information handled outside the App

- Links in the App open external pages, such as GitHub, in your browser. The policies of those services apply there.
- When you share an image of a theme, it is passed to the destination you choose.
- The App Store and TestFlight are operated by Apple. If your device settings allow sharing with app developers, or if you send feedback from TestFlight, the operator receives crash records and similar information through Apple.

## Changes

This page is updated when the policy changes. The history is available on GitHub. Before adding any feature that sends information outside your device, this policy will be revised.

## Contact

Please use [GitHub Issues](https://github.com/1llum1n4t1s/KuzuKey-iOS/issues). Issues are public, so please do not include personal information or the text you typed.
