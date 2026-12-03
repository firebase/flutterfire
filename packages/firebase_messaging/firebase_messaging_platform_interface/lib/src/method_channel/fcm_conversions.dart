// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:firebase_messaging_platform_interface/src/pigeon/messages.pigeon.dart';

import '../utils.dart';

RemoteMessage remoteMessageFromFcm(FcmRemoteMessage message) {
  return RemoteMessage(
    senderId: message.senderId,
    category: message.category,
    actionIdentifier: message.actionIdentifier,
    collapseKey: message.collapseKey,
    contentAvailable: message.contentAvailable ?? false,
    data: _stringMap(message.data),
    from: message.from,
    messageId: message.messageId,
    messageType: message.messageType,
    mutableContent: message.mutableContent ?? false,
    notification: message.notification == null
        ? null
        : _notificationFromFcm(message.notification!),
    sentTime: message.sentTime == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(message.sentTime!),
    threadId: message.threadId,
    ttl: message.ttl,
  );
}

NotificationSettings notificationSettingsFromFcm(
  FcmNotificationSettings value,
) {
  return convertToNotificationSettings(<String, int>{
    if (value.authorizationStatus != null)
      'authorizationStatus': value.authorizationStatus!,
    if (value.timeSensitive != null) 'timeSensitive': value.timeSensitive!,
    if (value.criticalAlert != null) 'criticalAlert': value.criticalAlert!,
    if (value.alert != null) 'alert': value.alert!,
    if (value.announcement != null) 'announcement': value.announcement!,
    if (value.badge != null) 'badge': value.badge!,
    if (value.carPlay != null) 'carPlay': value.carPlay!,
    if (value.lockScreen != null) 'lockScreen': value.lockScreen!,
    if (value.notificationCenter != null)
      'notificationCenter': value.notificationCenter!,
    if (value.showPreviews != null) 'showPreviews': value.showPreviews!,
    if (value.sound != null) 'sound': value.sound!,
    if (value.providesAppNotificationSettings != null)
      'providesAppNotificationSettings': value.providesAppNotificationSettings!,
  });
}

Map<String, dynamic> _stringMap(Map<String?, String?>? data) {
  if (data == null) {
    return <String, dynamic>{};
  }
  return <String, dynamic>{
    for (final entry in data.entries)
      if (entry.key != null) entry.key!: entry.value,
  };
}

RemoteNotification _notificationFromFcm(FcmRemoteNotification notification) {
  return RemoteNotification(
    title: notification.title,
    titleLocArgs: _strings(notification.titleLocArgs),
    titleLocKey: notification.titleLocKey,
    body: notification.body,
    bodyLocArgs: _strings(notification.bodyLocArgs),
    bodyLocKey: notification.bodyLocKey,
    android: notification.android == null
        ? null
        : AndroidNotification(
            channelId: notification.android!.channelId,
            clickAction: notification.android!.clickAction,
            color: notification.android!.color,
            count: notification.android!.count,
            imageUrl: notification.android!.imageUrl,
            link: notification.android!.link,
            priority: convertToAndroidNotificationPriority(
              notification.android!.priority,
            ),
            smallIcon: notification.android!.smallIcon,
            sound: notification.android!.sound,
            ticker: notification.android!.ticker,
            tag: notification.android!.tag,
            visibility: convertToAndroidNotificationVisibility(
              notification.android!.visibility,
            ),
          ),
    apple: notification.apple == null
        ? null
        : AppleNotification(
            badge: notification.apple!.badge,
            imageUrl: notification.apple!.imageUrl,
            subtitle: notification.apple!.subtitle,
            subtitleLocArgs: _strings(notification.apple!.subtitleLocArgs),
            subtitleLocKey: notification.apple!.subtitleLocKey,
            sound: notification.apple!.sound == null
                ? null
                : AppleNotificationSound(
                    critical: notification.apple!.sound!.critical ?? false,
                    name: notification.apple!.sound!.name,
                    volume: notification.apple!.sound!.volume ?? 0,
                  ),
          ),
    web: notification.web == null
        ? null
        : WebNotification(
            analyticsLabel: notification.web!.analyticsLabel,
            image: notification.web!.image,
            link: notification.web!.link,
          ),
  );
}

List<String> _strings(List<String?>? values) {
  if (values == null) {
    return const <String>[];
  }
  return values.whereType<String>().toList();
}
