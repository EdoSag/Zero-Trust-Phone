// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get block => 'Block';

  @override
  String get call => 'Call';

  @override
  String get privateNumber => 'Private number';

  @override
  String get voicemail => 'Voicemail';

  @override
  String callName(String name) {
    return 'Call $name';
  }

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get retentionForever => 'Forever';

  @override
  String get retention24h => '24 hours';

  @override
  String retentionDays(int days) {
    return '$days days';
  }

  @override
  String get dialpadNoUnlock => 'Dialpad, no unlock needed';

  @override
  String get conferenceCall => 'Conference call';

  @override
  String get callEnded => 'Call ended';

  @override
  String get hide => 'Hide';

  @override
  String get endCall => 'End call';

  @override
  String get declineWithMessage => 'Decline and send a message';

  @override
  String get writeYourOwn => 'Write your own…';

  @override
  String get send => 'Send';

  @override
  String get mute => 'Mute';

  @override
  String get unmute => 'Unmute';

  @override
  String get carAudio => 'Car audio';

  @override
  String get phoneAudio => 'Phone audio';

  @override
  String get speaker => 'Speaker';

  @override
  String get incomingCall => 'Incoming call';

  @override
  String get chooseSim => 'Choose a SIM';

  @override
  String get calling => 'Calling…';

  @override
  String get onHold => 'On hold';

  @override
  String get connected => 'Connected';

  @override
  String callWithAccount(String account) {
    return 'Call with $account';
  }

  @override
  String get decline => 'Decline';

  @override
  String get endAndAnswer => 'End & answer';

  @override
  String get holdAndAnswer => 'Hold & answer';

  @override
  String get answer => 'Answer';

  @override
  String get replyWithMessage => 'Reply with a message';

  @override
  String get keypad => 'Keypad';

  @override
  String get audio => 'Audio';

  @override
  String get resume => 'Resume';

  @override
  String get hold => 'Hold';

  @override
  String get merge => 'Merge';

  @override
  String get addCall => 'Add call';

  @override
  String get bluetooth => 'Bluetooth';

  @override
  String get headset => 'Headset';

  @override
  String get phoneEarpiece => 'Phone';

  @override
  String get swap => 'Swap';

  @override
  String get defaultPhoneApp => 'Default Phone app';

  @override
  String get defaultPhoneAppOn => 'ZT Phone handles your calls';

  @override
  String get defaultPhoneAppOff =>
      'Another app handles calls. Tap to switch to ZT Phone';

  @override
  String get namesFromContacts => 'Names from ZT Contacts';

  @override
  String namesFromContactsBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count contacts, encrypted on this phone. Edit them in ZT Contacts',
      one: '1 contact, encrypted on this phone. Edit them in ZT Contacts',
    );
    return '$_temp0';
  }

  @override
  String get keepCallHistory => 'Keep call history';

  @override
  String get callProtection => 'Call protection';

  @override
  String get blockedNumbers => 'Blocked numbers';

  @override
  String get quickReplies => 'Quick replies';

  @override
  String get quickRepliesBody => 'Texts to send when you decline a call';

  @override
  String get speedDial => 'Speed dial';

  @override
  String get speedDialBody => 'Hold 2 to 9 on the dialpad';

  @override
  String get voicemailBody =>
      'Hold 1 on the dialpad to call it. Tap for your carrier\'s voicemail settings';

  @override
  String get callHistoryBackup => 'Call history backup';

  @override
  String get backupOn => 'On, end-to-end encrypted';

  @override
  String get off => 'Off';

  @override
  String get dndStarred => 'Do Not Disturb and starred contacts';

  @override
  String get dndStarredBody =>
      'Android lets starred contacts through Do Not Disturb only if it can see them. Turn on \"Show in Phone and Messages\" in ZT Contacts settings for that.';

  @override
  String get unknownSilenced => 'Unknown callers silenced';

  @override
  String get unknownToVoicemail => 'Unknown callers to voicemail';

  @override
  String get hiddenBlocked => 'hidden numbers blocked';

  @override
  String prefixesBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blocked prefixes',
      one: '1 blocked prefix',
    );
    return '$_temp0';
  }

  @override
  String get protectionOff =>
      'Off. Silence unknown callers, block hidden numbers or prefixes';

  @override
  String get retentionBody =>
      'Older calls are deleted from this phone\'s call history, also for other apps.';

  @override
  String get addANumber => 'Add a number';

  @override
  String get noBlockedNumbers =>
      'No blocked numbers.\nBlock a number from Recents or from here.';

  @override
  String get unblock => 'Unblock';

  @override
  String get blockANumber => 'Block a number';

  @override
  String get phoneNumber => 'Phone number';

  @override
  String get next => 'Next';

  @override
  String get sendAMessage => 'Send a message';

  @override
  String get callHistory => 'Call history';

  @override
  String get ringtoneVoicemailSim =>
      'Default number, ringtone, voicemail and SIM';

  @override
  String get addToContacts => 'Add to contacts';

  @override
  String get editBeforeCalling => 'Edit number before calling';

  @override
  String get copyNumber => 'Copy number';

  @override
  String get blockNumber => 'Block number';

  @override
  String get blockNumberBody => 'Calls from it are silently declined';

  @override
  String get setAsPhoneToBlock =>
      'Set ZT Phone as your Phone app to block numbers';

  @override
  String blockNumberQuestion(String number) {
    return 'Block $number?';
  }

  @override
  String get blockNumberExplain =>
      'You won\'t get calls or texts from this number. Android keeps the list, so it also applies in other phone and messaging apps.';

  @override
  String numberBlocked(String number) {
    return '$number blocked';
  }

  @override
  String get reset => 'Reset';

  @override
  String get add => 'Add';

  @override
  String get quickRepliesExplain =>
      'Offered when a call comes in. The text goes out through your messaging app, from your number.';

  @override
  String get newReply => 'New reply';

  @override
  String get editReply => 'Edit reply';

  @override
  String get unlockToChangeSpeedDial => 'Unlock ZT Phone to change speed dial';

  @override
  String get hold1 => 'Hold 1 on the dialpad';

  @override
  String get notSet => 'Not set';

  @override
  String get remove => 'Remove';

  @override
  String get speedDialExplain =>
      'Hold a number on the dialpad to call. Saved encrypted in your account.';

  @override
  String speedDialSearch(int digit) {
    return 'Speed dial $digit: search contacts';
  }

  @override
  String get noContactsWithNumber => 'No contacts with a phone number';

  @override
  String get backUpCallHistory => 'Back up call history';

  @override
  String get backUpCallHistoryBody =>
      'End-to-end encrypted in your account, so a new phone can get it back. Only you can read it.';

  @override
  String backedUpCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Backed up $count calls',
      one: 'Backed up 1 call',
    );
    return '$_temp0';
  }

  @override
  String get backupDeleted => 'Backup turned off and deleted';

  @override
  String get backUpNow => 'Back up now';

  @override
  String get alreadyUpToDate => 'Already up to date';

  @override
  String get restoreToPhone => 'Restore to this phone';

  @override
  String get restoreToPhoneBody =>
      'Adds backed-up calls missing from this phone\'s history';

  @override
  String get nothingToRestore => 'Nothing to restore';

  @override
  String restoredCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restored $count calls',
      one: 'Restored 1 call',
    );
    return '$_temp0';
  }

  @override
  String get backupExplain =>
      'The backup follows \"Keep call history\": older calls are removed from it too. Deleting a call in Recents also deletes its backup.';

  @override
  String get unknownCallersHeader => 'Calls from numbers not in your contacts';

  @override
  String get blockHidden => 'Block hidden numbers';

  @override
  String get blockHiddenBody => 'Private and unknown caller IDs';

  @override
  String get blockedPrefixes => 'Blocked prefixes and countries';

  @override
  String get blockedPrefixesBody =>
      'Block every number that starts with, for example, +1900 or a whole country such as +44';

  @override
  String get addPrefix => 'Add prefix';

  @override
  String removePrefix(String prefix) {
    return 'Remove $prefix';
  }

  @override
  String get protectionExplain =>
      'Contacts you block or send to voicemail in ZT Contacts are handled here too. Rules work while ZT Phone is locked, and your contacts always ring unless you send them to voicemail.';

  @override
  String get blockStartingWith => 'Block numbers starting with';

  @override
  String get unknownRing => 'Ring as usual';

  @override
  String get unknownSilence => 'Silence (they still show in Recents)';

  @override
  String get unknownVoicemail => 'Send to voicemail';

  @override
  String couldntOpenContacts(String reason) {
    return 'Couldn\'t open your contacts. $reason';
  }

  @override
  String noContactsMatch(String query) {
    return 'No contacts match \"$query\"';
  }

  @override
  String get noFavoritesContacts =>
      'No favorites yet.\nStar contacts in ZT Contacts and they show up here.';

  @override
  String get contactsComeFrom =>
      'Your contacts come from ZT Contacts, end-to-end encrypted with the same account. Add some there and they show up here.';

  @override
  String get getZtContacts => 'Get ZT Contacts';

  @override
  String get deleteThisHistory => 'Delete this history';

  @override
  String get message => 'Message';

  @override
  String get callSettings => 'Call settings';

  @override
  String get noCallsInHistory => 'No calls in this phone\'s history.';

  @override
  String dayAndTime(String day, String time) {
    return '$day, $time';
  }

  @override
  String deleteCallsQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count calls from history?',
      one: 'Delete 1 call from history?',
    );
    return '$_temp0';
  }

  @override
  String durationSeconds(int seconds) {
    return '$seconds sec';
  }

  @override
  String get incoming => 'Incoming';

  @override
  String get outgoing => 'Outgoing';

  @override
  String get missed => 'Missed';

  @override
  String get declined => 'Declined';

  @override
  String get blocked => 'Blocked';

  @override
  String get noFavoritesFrequent =>
      'No favorites yet.\nStar contacts in ZT Contacts and they show up here, with the people you call most.';

  @override
  String get frequent => 'Frequent';

  @override
  String get searchCalls => 'Search calls';

  @override
  String get searchContacts => 'Search contacts';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get settings => 'Settings';

  @override
  String get dialpad => 'Dialpad';

  @override
  String get favorites => 'Favorites';

  @override
  String get recents => 'Recents';

  @override
  String get contacts => 'Contacts';

  @override
  String get callAlertsOff =>
      'Incoming calls can\'t show on the lock screen or as a notification. Allow call notifications for ZT Phone.';

  @override
  String get allow => 'Allow';

  @override
  String get makeDefault =>
      'Make ZT Phone your Phone app to answer calls here, see your call history and block numbers.';

  @override
  String get setAsDefault => 'Set as default';

  @override
  String get ringtone => 'Ringtone';

  @override
  String get phoneRingtone => 'The phone\'s ringtone';

  @override
  String get custom => 'Custom';

  @override
  String get vibration => 'Vibration';

  @override
  String get phoneVibration => 'The phone\'s vibration';

  @override
  String get vibrationShort => 'Short pulses';

  @override
  String get vibrationLong => 'Long pulses';

  @override
  String get vibrationHeartbeat => 'Heartbeat';

  @override
  String get vibrationRapid => 'Rapid';

  @override
  String get vibrationNone => 'No vibration';

  @override
  String get sendToVoicemail => 'Send calls to voicemail';

  @override
  String get sendToVoicemailBody =>
      'Their calls don\'t ring; they can leave a message';

  @override
  String get callWith => 'Call with';

  @override
  String get askOrDefault => 'Ask or use the default';

  @override
  String get callSettingsExplain =>
      'Saved encrypted in your account, so a new phone gets them too. They work while ZT Phone is locked; the phone keeps only a scrambled form of the numbers for that.';

  @override
  String get filterAll => 'All';

  @override
  String couldntReadHistory(String reason) {
    return 'Couldn\'t read your call history.\n$reason';
  }

  @override
  String noCallsMatch(String query) {
    return 'No calls match \"$query\"';
  }

  @override
  String get noCallsYet =>
      'No calls yet.\nCalls you make and get show up here.';

  @override
  String get noMissedCalls => 'No missed calls';

  @override
  String get noIncomingCalls => 'No incoming calls';

  @override
  String get noOutgoingCalls => 'No outgoing calls';

  @override
  String get noBlockedCalls => 'No blocked calls';

  @override
  String get deleteThisCall => 'Delete this call from history?';

  @override
  String noSpeedDialOn(String digit) {
    return 'No speed dial on $digit';
  }

  @override
  String get pickContactForKey =>
      'Pick a contact to call when you hold this key.';

  @override
  String get pickContact => 'Pick contact';

  @override
  String get keyZeroHold => '0, hold for plus';

  @override
  String get keyOneHold => '1, hold for voicemail';

  @override
  String get nativePrivateNumber => 'Private number';

  @override
  String get nativeMissedCall => 'Missed call';

  @override
  String get nativeMissedCalls => '%d missed calls';

  @override
  String get nativeLatestFrom => 'Latest from %s';

  @override
  String get nativeCallBack => 'Call back';

  @override
  String get nativeNewVoicemail => 'New voicemail';

  @override
  String get nativeVoicemailMessages => '%d messages. Tap to call voicemail';

  @override
  String get nativeTapToCallVoicemail => 'Tap to call voicemail';

  @override
  String get nativeCallVoicemail => 'Call voicemail';

  @override
  String get nativeMissedChannel => 'Missed calls';

  @override
  String get nativeIncomingChannel => 'Incoming calls';

  @override
  String get nativeOngoingChannel => 'Ongoing calls';

  @override
  String get nativeOngoingCall => 'Ongoing call';

  @override
  String get nativeHangUp => 'Hang up';

  @override
  String get replyCantTalk => 'Can\'t talk now. I\'ll call you back.';

  @override
  String get replyDriving => 'I\'m driving. I\'ll call you soon.';

  @override
  String get replyMeeting => 'In a meeting. Can you text me?';

  @override
  String get replyOnMyWay => 'On my way.';

  @override
  String get accept => 'Accept';

  @override
  String get rtt => 'RTT';

  @override
  String get video => 'Video';

  @override
  String get videoCall => 'Video call';

  @override
  String get incomingVideoCall => 'Incoming video call';

  @override
  String get answerVoice => 'Voice';

  @override
  String get answerVideo => 'Video';

  @override
  String get rttRequestBody => 'They want to switch to real-time text (RTT).';

  @override
  String get videoRequestBody => 'They want to switch to video.';

  @override
  String get rttFailed => 'Real-time text isn\'t available on this call.';

  @override
  String get videoFailed =>
      'Video couldn\'t start. Your carrier may not allow it on this call.';

  @override
  String get rttHint =>
      'Type to talk. They see each letter as you type it, and their words appear here as they type.';

  @override
  String get rttTypeHere => 'Type a message';

  @override
  String get rttSeesTyping => 'Sent as you type';

  @override
  String get rttYouSaid => 'You';

  @override
  String get rttTheySaid => 'Them';

  @override
  String get waitingForVideo => 'Waiting for video';

  @override
  String get cameraOff => 'Camera off';

  @override
  String get cameraOn => 'Camera on';

  @override
  String get switchCamera => 'Flip';

  @override
  String get voiceOnly => 'Voice only';

  @override
  String get callAccessibility => 'Accessibility and video';

  @override
  String get callAccessibilityBody =>
      'Real-time text (RTT), TTY and video calls';

  @override
  String get startWithRtt => 'Start calls with real-time text';

  @override
  String get startWithRttBody =>
      'Type and read during calls, with or instead of talking. The other person sees each letter as you type. You can also turn on RTT during any call that supports it.';

  @override
  String get rttAvailable => 'Your carrier offers RTT on this phone';

  @override
  String get rttNotAvailable => 'RTT isn\'t offered on this phone right now';

  @override
  String get rttNotAvailableBody =>
      'RTT needs your carrier\'s support. On many phones it also needs RTT switched on in Android\'s accessibility settings, under TTY and RTT below.';

  @override
  String get videoCalling => 'Carrier video calls';

  @override
  String get videoAvailable =>
      'Available. Look for the video button when you call, or turn video on during a call.';

  @override
  String get videoNotAvailable =>
      'Not offered right now. Video calls need your carrier\'s VoLTE and video calling, which you may need to turn on in Android\'s SIM settings.';

  @override
  String get ttySettings => 'TTY mode and RTT settings';

  @override
  String get ttySettingsBody =>
      'Opens your phone\'s built-in call accessibility settings. Android lets only the built-in Phone app change TTY mode.';

  @override
  String get ttySettingsMissing =>
      'This phone has no built-in screen for TTY mode, and Android doesn\'t let other apps change it.';

  @override
  String get callAccessibilityPrivacy =>
      'Real-time text and video go over your carrier\'s network, straight to the other person. ZT Phone never sends them to its servers or keeps them after the call.';

  @override
  String get pasteNumber => 'Paste a number';

  @override
  String get noNumberInText => 'No phone number found in the copied text';

  @override
  String get whichNumber => 'Which number?';

  @override
  String get dialWithPauses => 'Dial with pauses';

  @override
  String get dialWithPausesShort => 'Wait, then send a code or menu choice';

  @override
  String get dialWithPausesExplain =>
      'For phone menus, conference codes and voicemail PINs: call, wait, then send the digits for you. Save it and it\'s one tap next time.';

  @override
  String get dialShortcutDefaultLabel => 'Call with code';

  @override
  String get dialShortcutName => 'Name';

  @override
  String get dialShortcutNameHint => 'Voicemail PIN, Work conference…';

  @override
  String get numberToCall => 'Number to call';

  @override
  String get addPause => 'Wait 3 seconds';

  @override
  String get addWaitForTap => 'Wait for my tap';

  @override
  String get addTones => 'Send digits';

  @override
  String get dialsAs => 'Dials';

  @override
  String get callNow => 'Call now';

  @override
  String pauseSeconds(int seconds) {
    return 'Wait about $seconds seconds';
  }

  @override
  String get shorterPause => 'Shorter';

  @override
  String get longerPause => 'Longer';

  @override
  String get waitForTapStep => 'Wait until I tap Send on the call screen';

  @override
  String get tonesToSend => 'Digits to send';

  @override
  String get removeStep => 'Remove step';

  @override
  String get edit => 'Edit';

  @override
  String get hideMyNumber => 'Hide my number on this call';

  @override
  String get showMyNumber => 'Show my number on this call';

  @override
  String get numberHidden => 'My number hidden';

  @override
  String get keyStarHold => 'Star, hold for a pause';

  @override
  String get keyHashHold => 'Hash, hold for wait';

  @override
  String get callWithNumberHidden => 'Call with my number hidden';

  @override
  String get callWithNumberHiddenBody =>
      'They see \"Private number\", if your carrier allows it. Emergency numbers always see your number.';

  @override
  String get hideMyNumberForContact => 'Hide my number';

  @override
  String get hideMyNumberForContactBody =>
      'Every call to this contact shows \"Private number\", if your carrier allows it. Emergency numbers always see your number.';

  @override
  String timeTomorrow(String time) {
    return '$time tomorrow';
  }

  @override
  String timeYesterday(String time) {
    return '$time yesterday';
  }

  @override
  String timeRange(String from, String to) {
    return '$from–$to';
  }

  @override
  String countryTimeThere(String country, String time) {
    return '$country · $time there now';
  }

  @override
  String sendTonesQuestion(String tones) {
    return 'Send $tones now?';
  }

  @override
  String get skip => 'Skip';

  @override
  String get privateCallLog => 'Private call log';

  @override
  String get privateCallLogBody =>
      'Calls with this contact are kept only in your encrypted vault, not in Android\'s shared call history that other apps can read. Your carrier still keeps its own record.';

  @override
  String movedToVault(int count) {
    return 'Moved $count past calls into the vault';
  }

  @override
  String get callStats => 'Call stats';

  @override
  String get statsWeek => '7 days';

  @override
  String get statsMonth => '30 days';

  @override
  String get statsYear => 'Year';

  @override
  String get statsCalls => 'Calls';

  @override
  String statsInOut(int incoming, int outgoing) {
    return '$incoming in · $outgoing out';
  }

  @override
  String get statsTalkTime => 'Talk time';

  @override
  String get statsAverageCall => 'Average call';

  @override
  String get statsLastWeeks => 'Last 8 weeks';

  @override
  String get statsMostTalked => 'Who you talk to most';

  @override
  String statsPersonLine(int calls, String talk) {
    return '$calls calls · $talk';
  }

  @override
  String statsWeekBar(String start, int calls, String talk) {
    return 'Week of $start: $calls calls, $talk';
  }

  @override
  String get statsPrivacy =>
      'Worked out on this phone from your call history. Nothing is sent anywhere.';

  @override
  String talkMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String talkHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String remindMeToCallBack(String name) {
    return 'Remind me to call $name back';
  }

  @override
  String get remindMeToCallBackShort => 'Remind me to call back';

  @override
  String get remindMeToCallBackBody =>
      'A reminder here, and a task in ZT Tasks';

  @override
  String get callBackLater => 'Call back later';

  @override
  String get in15Minutes => 'In 15 minutes';

  @override
  String get in1Hour => 'In 1 hour';

  @override
  String get in3Hours => 'In 3 hours';

  @override
  String get tonight => 'Tonight';

  @override
  String get tomorrowMorning => 'Tomorrow morning';

  @override
  String get pickATime => 'Pick a date and time';

  @override
  String get callBackExplain =>
      'ZT Phone reminds you at that time and adds a task to ZT Tasks. Both are done once you call back.';

  @override
  String callBackSetWithTask(String time) {
    return 'I\'ll remind you at $time. Added to ZT Tasks.';
  }

  @override
  String callBackSetNoTask(String time) {
    return 'I\'ll remind you at $time. ZT Tasks couldn\'t be reached, so no task was added.';
  }

  @override
  String callBackTaskTitle(String name) {
    return 'Call $name back';
  }

  @override
  String callBackName(String name) {
    return 'Call back $name';
  }

  @override
  String callBackDue(String time) {
    return 'Due since $time';
  }

  @override
  String get cancelReminder => 'Cancel reminder';

  @override
  String get nativeCallBackReminder => 'Call back %s';

  @override
  String get nativeCallBackChannel => 'Call back reminders';

  @override
  String get nativeRemindMe => 'Remind me';

  @override
  String get numberHiddenNotice =>
      'Your number is hidden on this call if your carrier allows it. Emergency numbers always see it.';

  @override
  String get privateLogLimitsTitle => 'Before you turn it on';

  @override
  String get privateLogLimitsIntro =>
      'ZT Phone moves these calls into your vault, but Android doesn\'t let any Phone app keep a call out of its shared history entirely:';

  @override
  String get privateLogLimitSeconds =>
      'Each call shows in Android\'s shared history for a few seconds after it ends, until ZT Phone moves it.';

  @override
  String get privateLogLimitDefault =>
      'If ZT Phone isn\'t your default Phone app, calls stay there until you next open ZT Phone.';

  @override
  String get privateLogLimitCarrier =>
      'Your carrier\'s records and bill still list every call.';

  @override
  String get turnOn => 'Turn on';

  @override
  String get notNow => 'Not now';

  @override
  String get exactRemindersTitle => 'Remind you on the minute?';

  @override
  String get exactRemindersBody =>
      'Android lets ZT Phone ring a reminder at the exact minute only if you allow \"Alarms & reminders\" for it. Without that, reminders still come, but can be a few minutes late.';

  @override
  String get callBackMayBeLate => 'Reminders can be a few minutes late';

  @override
  String get callBackMayBeLateBody =>
      'Tap to allow \"Alarms & reminders\" for exact times';

  @override
  String get returnToCall => 'Return to call';

  @override
  String get rememberSimForNumber => 'Remember for this number';

  @override
  String get rememberSimForNumberBody =>
      'Next time this SIM is used without asking';

  @override
  String get callHoldForSim => 'Call (hold to pick the SIM)';

  @override
  String get simPerNumber => 'SIM for each number';

  @override
  String get simPerNumberShort => 'Numbers that always use the same SIM';

  @override
  String get simPerNumberBody =>
      'On a phone with two SIMs, ZT Phone asks which one to use unless Android has a default SIM for calls. Tick \"Remember for this number\" on that question and the number always uses the same SIM. Hold the call button to choose again. A SIM set for a contact always wins.';

  @override
  String get simPerNumberEmpty => 'No numbers yet';

  @override
  String get forget => 'Forget';

  @override
  String get keypadAndHandling => 'Keypad and handling';

  @override
  String get keypadAndHandlingBody =>
      'Big keys, one-handed mode, key tones, flip to silence';

  @override
  String get largeKeys => 'Big keys';

  @override
  String get largeKeysBody => 'Larger keys and digits on the dialpad';

  @override
  String get oneHandedMode => 'One-handed mode';

  @override
  String get oneHandedModeBody =>
      'A narrower keypad on one side, in reach of your thumb. The arrow beside it moves it across.';

  @override
  String get handLeft => 'Left';

  @override
  String get handRight => 'Right';

  @override
  String get keypadMoveLeft => 'Move keypad left';

  @override
  String get keypadMoveRight => 'Move keypad right';

  @override
  String get keyTones => 'Key tones';

  @override
  String get keyTonesBody =>
      'A short tone for each key, at the phone\'s keypad volume. Silent when the phone is on silent.';

  @override
  String get keyVibration => 'Key vibration';

  @override
  String get vibrationLight => 'Light';

  @override
  String get vibrationStrong => 'Strong';

  @override
  String get handling => 'Handling';

  @override
  String get flipToSilence => 'Flip to silence';

  @override
  String get flipToSilenceBody =>
      'Turn a ringing phone face down to silence the call. It keeps ringing for the caller, and you can still answer.';

  @override
  String get pocketGuard => 'Pocket-dial guard';

  @override
  String get pocketGuardBody =>
      'Don\'t place a call while something covers the screen, like a pocket or a bag. Needs a proximity sensor.';

  @override
  String get pocketGuardStopped =>
      'Call not placed: the screen seems covered. Turn off the pocket-dial guard in Settings if this is wrong.';

  @override
  String get inMeetingDefaultMessage =>
      'I\'m in a meeting. I\'ll call you back soon.';

  @override
  String get meetingUntitled => 'Meeting';

  @override
  String meetingNow(String title) {
    return 'Now: $title';
  }

  @override
  String meetingToday(String time) {
    return 'Today $time';
  }

  @override
  String meetingTomorrow(String time) {
    return 'Tomorrow $time';
  }

  @override
  String meetingAt(String when, String title) {
    return '$when: $title';
  }

  @override
  String get callTools => 'More';

  @override
  String get callNote => 'Write a note';

  @override
  String get callNoteBody => 'Saved in ZT Notes';

  @override
  String callNoteTitle(String name) {
    return 'Call with $name';
  }

  @override
  String get callNoteHint => 'What to remember from this call';

  @override
  String get callNoteWhere =>
      'Kept encrypted on this phone, and moved into ZT Notes the next time you open ZT Phone.';

  @override
  String get callNoteSaved =>
      'Note saved. It moves to ZT Notes when you next open ZT Phone.';

  @override
  String get textMyCard => 'Text my card';

  @override
  String get textMyCardBody =>
      'Opens your SMS app with your name and number, ready to send';

  @override
  String get myCardNotSet => 'Set your card in ZT Phone Settings first';

  @override
  String get openCalendar => 'Open ZT Calendar';

  @override
  String get openCalendarBody =>
      'Check your shared calendars. The call keeps going.';

  @override
  String get calendarMissing => 'ZT Calendar isn\'t installed';

  @override
  String get calendarAndCalls => 'Calendar and calls';

  @override
  String get calendarAndCallsShort =>
      'Meetings on calls, and calls during meetings';

  @override
  String get calendarAndCallsBody =>
      'ZT Phone reads your ZT Calendar in the same account, on this phone only, to know when you meet people and when you\'re busy.';

  @override
  String get showMeetings => 'Show meetings with a contact';

  @override
  String get showMeetingsBody =>
      '\"Tomorrow 10:00: Design review\" on their calls and their contact sheet';

  @override
  String get callsDuringMeetings => 'Calls during a meeting';

  @override
  String get inMeetingRing => 'Ring as usual';

  @override
  String get inMeetingSilence => 'Ring silently';

  @override
  String get inMeetingSilenceBody => 'The call shows, without sound';

  @override
  String get inMeetingDecline => 'Decline with a text';

  @override
  String get inMeetingDeclineBody =>
      'The caller gets your message; the call shows in Recents';

  @override
  String get inMeetingMessage => 'Message';

  @override
  String get letRepeatCallersRing => 'Let repeat callers ring';

  @override
  String get letRepeatCallersRingBody =>
      'A second call from the same number within 15 minutes rings as usual, in case it\'s urgent';

  @override
  String get calendarAndCallsLimits =>
      'Counts timed events in your own ZT Calendar for the next 7 days; all-day events don\'t count. The times are refreshed each time ZT Phone opens, and only start and end times are kept on the phone for this.';

  @override
  String get myCard => 'My card';

  @override
  String get myCardShort => 'What \"Text my card\" sends during a call';

  @override
  String get myCardBody =>
      'During a call, \"Text my card\" opens your SMS app with this text to the other person, ready to send. It\'s kept encrypted on this phone so it works while ZT Phone is locked.';

  @override
  String get myCardPick => 'Choose from ZT Contacts';

  @override
  String get myCardText => 'Card text';

  @override
  String get homeScreenWidget => 'Home screen widget';

  @override
  String get widgetDetails => 'Show details on the home screen';

  @override
  String get widgetDetailsBody =>
      'Off: the Recent calls widget shows a lock and the number of new missed calls. On: it lists your latest calls, and the names of your ZT Contacts are stored unencrypted on this phone for the home screen. Private contacts never show';

  @override
  String get widgetRecents => 'Recent calls';

  @override
  String get widgetMissed => 'Missed calls';

  @override
  String get widgetSwitchView => 'Switch between recent and missed calls';

  @override
  String get widgetDialpad => 'Dialpad';

  @override
  String get widgetNoCalls => 'No calls yet';

  @override
  String get widgetNoMissed => 'No missed calls';

  @override
  String get widgetOpenToAllow => 'Open ZT Phone to allow the call log';

  @override
  String get widgetRecentsHidden =>
      'Turn on \"Show details on the home screen\" in ZT Phone settings to see your calls here';

  @override
  String get widgetYesterday => 'Yesterday';

  @override
  String get spamHeader => 'Numbers reported as spam';

  @override
  String get spamOff => 'Off (don\'t download the list)';

  @override
  String get spamWarn => 'Ring, with a warning on the call screen';

  @override
  String get spamSilence => 'Silence (they still show in Recents)';

  @override
  String get spamVoicemail => 'Send to voicemail';

  @override
  String get spamExplain =>
      'Once a week ZT Phone downloads a list of numbers many people reported as spam, from ZT Phone\'s own releases on GitHub, and uses it only if its signature checks out. Numbers are looked up on this phone: nothing about you or your calls is sent. Your contacts are never affected. Sources: complaints to the US Do Not Call registry (FTC) and numbers reported to ZT Phone.';

  @override
  String spamListInfo(String date, int count) {
    return 'List from $date, $count numbers';
  }

  @override
  String get spamListNone => 'No list downloaded yet';

  @override
  String get spamCheckNow => 'Check for a newer list';

  @override
  String get spamUpdated => 'The spam list is updated';

  @override
  String get spamUpToDate => 'The spam list is up to date';

  @override
  String get spamCheckFailed =>
      'Couldn\'t get the spam list. Check the connection and try again';

  @override
  String reportedSpam(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reported as spam $count times',
      one: 'Reported as spam',
    );
    return '$_temp0';
  }

  @override
  String get recordingsAndVoicemail => 'Recordings and voicemail';

  @override
  String get recordingsAndVoicemailShort =>
      'Recorded calls, visual voicemail and transcripts made on this phone';

  @override
  String get recordingSettings => 'Recording and transcripts';

  @override
  String get recordedCalls => 'Recorded calls';

  @override
  String get noRecordings => 'No recorded calls';

  @override
  String get noRecordingsBody =>
      'Turn on Record calls in settings, then tap More > Record call during a call.';

  @override
  String get noVisualVoicemail => 'No visual voicemail on this phone';

  @override
  String get noVisualVoicemailBody =>
      'Messages show here only when your carrier offers visual voicemail and it\'s set up on this phone. Otherwise call your voicemail from the dialpad (hold 1).';

  @override
  String get play => 'Play';

  @override
  String get stop => 'Stop';

  @override
  String get copy => 'Copy';

  @override
  String get retry => 'Try again';

  @override
  String get transcribe => 'Transcribe';

  @override
  String get inNotes => 'In ZT Notes';

  @override
  String get saveToNotes => 'Save to ZT Notes';

  @override
  String get savedToNotes => 'Saved to ZT Notes';

  @override
  String get notesSaveFailed =>
      'Couldn\'t save to ZT Notes. Try again when you\'re online';

  @override
  String get deleteRecordingQuestion => 'Delete this recording?';

  @override
  String get transcriptNeedsModel => 'Download a speech model first';

  @override
  String get transcriptNeedsModelBody =>
      'Transcripts are made on this phone with a speech model (the same ones ZT Keyboard uses). Download one once; nothing is sent anywhere.';

  @override
  String get transcriptNoAudio => 'There\'s no sound to transcribe';

  @override
  String get transcriptFailed =>
      'The transcript didn\'t work. Try again, or try another model';

  @override
  String get transcriptEmpty => '(No words were heard)';

  @override
  String get transcriptMadeOnPhone => 'Transcribed on this phone by ZT Phone';

  @override
  String voicemailFrom(String who) {
    return 'Voicemail from $who';
  }

  @override
  String minutesShort(int count) {
    return '$count min';
  }

  @override
  String get recordCalls => 'Record calls';

  @override
  String get recordCallsBody =>
      'Adds Record call to the call screen. Recordings stay on this phone, encrypted. Android decides what an app can hear during a call: on many phones, Pixel and GrapheneOS included, it\'s only silence. ZT Phone then stops and tells you.';

  @override
  String get recordCallsWarning =>
      'Recording laws differ by place. In some, everyone on the call must agree to be recorded, so tell the other person before you record. ZT Phone records only when you tap Record call, keeps the recording encrypted on this phone, and never uploads it.';

  @override
  String get microphoneNeeded =>
      'Recording needs the microphone. Allow it in Android settings';

  @override
  String get saveTranscripts => 'Save transcripts to ZT Notes';

  @override
  String get saveTranscriptsBody =>
      'New recordings are transcribed on this phone and saved as notes, encrypted, the next time ZT Phone is unlocked. Needs a speech model.';

  @override
  String get transcriptLanguage => 'Language of transcripts';

  @override
  String get languageAuto => 'Detect it';

  @override
  String get speechModels => 'Speech models';

  @override
  String get transcriptsUnavailable => 'Transcripts don\'t work on this phone';

  @override
  String get modelOnPhone => 'On this phone';

  @override
  String get modelNoSpace => 'Not enough space for this model';

  @override
  String get modelNoConnection =>
      'Couldn\'t reach the model list. Check the connection';

  @override
  String get modelFailed => 'The download didn\'t work. Try again';

  @override
  String get transcriptsExplain =>
      'Speech models come from ZT Keyboard\'s releases on GitHub and are checked before use. Recordings and voicemail are transcribed on this phone; nothing is sent anywhere. Larger models are more accurate and slower; a long call can take a few minutes.';

  @override
  String get recordCall => 'Record call';

  @override
  String get recordCallBody =>
      'Kept encrypted on this phone. If Android gives only silence, it stops and tells you';

  @override
  String get stopRecording => 'Stop recording';

  @override
  String get recordingKept =>
      'The recording is in Settings > History and recordings';

  @override
  String recordingFor(String time) {
    return 'Recording $time';
  }

  @override
  String get recordingSilent =>
      'Android gave ZT Phone only silence for this call, so nothing was recorded';

  @override
  String get recordingFailed =>
      'Recording couldn\'t start. Check that ZT Phone may use the microphone';

  @override
  String get groupCalls => 'Calls';

  @override
  String get groupProtection => 'Blocking and protection';

  @override
  String get groupHistory => 'History and recordings';

  @override
  String get groupConnected => 'Contacts and calendar';

  @override
  String get moreOptions => 'More options';

  @override
  String get summaryDefaultApp => 'ZT Phone handles your calls';

  @override
  String get summaryNotDefaultApp => 'Another app handles calls';

  @override
  String summaryHistory(String time) {
    return 'Call history kept: $time';
  }

  @override
  String summaryContacts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count contacts',
      one: '1 contact',
    );
    return '$_temp0';
  }

  @override
  String get kwDefaultApp => 'dialer default handler';

  @override
  String get kwKeypad => 'dialpad tones sounds vibration pocket proximity flip';

  @override
  String get kwQuickReplies => 'reject decline message sms text';

  @override
  String get kwSim => 'dual sim esim line carrier';

  @override
  String get kwAccessibility => 'rtt tty hearing aid text call';

  @override
  String get kwMyCard => 'business card qr share my number';

  @override
  String get kwSpeedDial => 'favorites shortcut hold digit';

  @override
  String get kwProtection =>
      'spam unknown hidden private prefix silence block robocall';

  @override
  String get kwDnd => 'do not disturb dnd starred favorites silent';

  @override
  String get kwBlocked => 'block blocked blacklist spam unblock';

  @override
  String get kwHistory => 'call log delete clear retention recents';

  @override
  String get kwHistoryBackup => 'backup sync restore call log';

  @override
  String get kwRecordings => 'record recording voicemail transcript audio';

  @override
  String get kwWidget => 'widget home screen recents names';

  @override
  String get kwContacts => 'contacts names address book refresh';

  @override
  String get kwCalendar => 'calendar meeting event reminder';

  @override
  String get medicalId => 'Medical ID';

  @override
  String get medicalIdShort =>
      'Allergies, medicines and who to call, on the lock screen';

  @override
  String get kwMedicalId =>
      'emergency ice allergies blood type paramedic lock screen meds medicines sos';

  @override
  String get medicalIdBody =>
      'In an emergency, whoever holds your phone can open your Medical ID from the lock screen without unlocking it: allergies, conditions, current medicines, blood type and who to call. It comes from ZT Meds and is kept encrypted on this phone, outside your vault, so it works while ZT Phone is locked.';

  @override
  String get medicalIdGet => 'Get from ZT Meds';

  @override
  String get medicalIdUpdate => 'Update from ZT Meds';

  @override
  String get medicalIdNoMeds =>
      'Install ZT Meds and fill in your Medical ID there first.';

  @override
  String get medicalIdLockScreen => 'Show on the lock screen';

  @override
  String get medicalIdLockScreenBody =>
      'A quiet \"Medical ID\" notice that opens this card without unlocking the phone';

  @override
  String get medicalIdNoticeBlocked =>
      'Notifications are off for ZT Phone, so the lock screen can\'t show it.';

  @override
  String get medicalIdOpenSettings => 'Open settings';

  @override
  String get medicalIdRemove => 'Remove from this phone';

  @override
  String medicalIdUpdated(String date) {
    return 'Updated $date. Changes in ZT Meds get here when you tap Update.';
  }

  @override
  String medicalIdBorn(String date) {
    return 'Born $date';
  }

  @override
  String get medicalIdAllergies => 'Allergies';

  @override
  String get medicalIdConditions => 'Conditions';

  @override
  String get medicalIdMedicines => 'Current medicines';

  @override
  String get medicalIdBloodType => 'Blood type';

  @override
  String get medicalIdNotes => 'Other important information';

  @override
  String get medicalIdContacts => 'Emergency contacts';

  @override
  String get medicalIdNoneRecorded => 'None recorded';

  @override
  String get medicalIdNone => 'There is no Medical ID on this phone';

  @override
  String medicalIdCall(String name) {
    return 'Call $name';
  }

  @override
  String get medicalIdClose => 'Close';

  @override
  String get nativeMedicalIdTap =>
      'Tap for allergies, medicines and emergency contacts';

  @override
  String get nativeMedicalIdChannel => 'Medical ID on the lock screen';

  @override
  String get callDefault => 'Call (default)';

  @override
  String get sendEmail => 'Send an email';

  @override
  String get sendEmailDefault => 'Send an email (default)';

  @override
  String get noMailApp => 'No app on this phone can write an email.';

  @override
  String get holdToMakeDefault =>
      'Touch and hold a number or address to make it the one a tap uses.';

  @override
  String get defaultNumber => 'Default number';

  @override
  String get defaultEmail => 'Default email';

  @override
  String defaultNumberSet(String name, String number) {
    return '$name\'s default number is now $number';
  }

  @override
  String defaultEmailSet(String name, String email) {
    return '$name\'s default email is now $email';
  }
}
