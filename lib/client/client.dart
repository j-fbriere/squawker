import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:dart_twitter_api/src/utils/date_utils.dart';
import 'package:dart_twitter_api/twitter_api.dart';
import 'package:ffcache/ffcache.dart';
import 'package:squawker/generated/l10n.dart';
import 'package:squawker/profile/profile_model.dart';
import 'package:squawker/user.dart';
import 'package:squawker/utils/cache.dart';
import 'package:squawker/utils/iterables.dart';
import 'package:squawker/utils/misc.dart';
import 'package:squawker/client/client_account.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:quiver/iterables.dart';

const Duration _defaultTimeout = Duration(seconds: 30);

class _SquawkerTwitterClientAllowUnauthenticated extends _SquawkerTwitterClient {
  @override
  Future<http.Response> get(Uri uri, {Map<String, String>? headers, Duration? timeout}) async {
    return getWithRateFetchCtx(uri, headers: headers, timeout: timeout, allowUnauthenticated: true);
  }
}

class _SquawkerTwitterClient extends TwitterClient {
  static final log = Logger('_SquawkerTwitterClient');

  _SquawkerTwitterClient() : super(consumerKey: '', consumerSecret: '', token: '', secret: '');

  @override
  Future<http.Response> get(Uri uri, {Map<String, String>? headers, Duration? timeout}) async {
    return getWithRateFetchCtx(uri, headers: headers, timeout: timeout);
  }

  Future<http.Response> getWithRateFetchCtx(Uri uri, {Map<String, String>? headers, Duration? timeout, RateFetchContext? fetchContext, bool allowUnauthenticated = false}) async {
    try {
      if (allowUnauthenticated && !TwitterAccount.hasAccountAvailable()) {
        log.info('(Unauthenticated) Fetching $uri');
      }
      else {
        log.info('Fetching $uri');
      }
      http.Response response = await TwitterAccount.fetch(uri, headers: headers, fetchContext: fetchContext, allowUnauthenticated: allowUnauthenticated).timeout(timeout ?? _defaultTimeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      } else {
        log.severe('The request ${uri.path} has a response in error: ${response.statusCode} - ${utf8.decode(response.bodyBytes.toList())}');
        return Future.error(response);
      }
    }
    on Exception catch (err) {
      if (err is! TwitterAccountException && err is! RateLimitException) {
        log.severe('The request ${uri.path} has an error: ${err.toString()}');
      }
      return Future.error(ExceptionResponse(err));
    }
  }

}

class UnknownProfileResultType implements Exception {
  final String type;
  final String message;
  final String uri;

  UnknownProfileResultType(this.type, this.message, this.uri);

  @override
  String toString() {
    return 'Unknown profile result type: {type: $type, message: $message, uri: $uri}';
  }
}

class UnknownProfileUnavailableReason implements Exception {
  final String reason;
  final String uri;

  UnknownProfileUnavailableReason(this.reason, this.uri);

  @override
  String toString() {
    return 'Unknown profile unavailable reason: {reason: $reason, uri: $uri}';
  }
}

class Twitter {
  static final TwitterApi _twitterApi = TwitterApi(client: _SquawkerTwitterClient());
  static final TwitterApi _twitterApiAllowUnauthenticated = TwitterApi(client: _SquawkerTwitterClientAllowUnauthenticated());

  static final FFCache _cache = FFCache();

  static const graphqlSearchTimelineUriPath = '/i/api/graphql/sWZ1gDRWJeyq091NSuyu8A/SearchTimeline';
  static const searchTweetsUriPath = '/1.1/search/tweets.json';

  static final Map<String, String> defaultParams = {
    'include_profile_interstitial_type': '1',
    'include_blocking': '1',
    'include_blocked_by': '1',
    'include_followed_by': '1',
    'include_mute_edge': '1',
    'include_can_dm': '1',
    'include_can_media_tag': '1',
    'include_ext_has_nft_avatar': '1',
    'include_ext_is_blue_verified': '1',
    'skip_status': '1',
    'cards_platform': 'Web-12',
    'include_cards': '1',
    'include_ext_alt_text': '1',
    'include_ext_limited_action_results': '0',
    'include_quote_count': '1',
    'include_reply_count': '1',
    'tweet_mode': 'extended',
    'include_ext_collab_control': '1',
    'include_entities': '1',
    'include_user_entities': '1',
    'include_ext_media_color': '1',
    'include_ext_media_availability': '1',
    'include_ext_sensitive_media_warning': '1',
    'include_ext_trusted_friends_metadata': '1',
    'send_error_codes': '1',
    'simple_quoted_tweet': '1',
    'pc': '1',
    'spelling_corrections': '1',
    'include_ext_edit_control': '1',
    'ext': 'mediaStats,highlightedLabel,hasNftAvatar,voiceInfo,enrichments,superFollowMetadata,unmentionInfo,editControl,collab_control,vibe,'
  };

  static Map<String, dynamic> defaultFeatures = {
    'android_ad_formats_media_component_render_overlay_enabled': false,
    'android_graphql_skip_api_media_color_palette': false,
    'android_professional_link_spotlight_display_enabled': false,
    'articles_api_enabled': false,
    'articles_preview_enabled': true,
    'blue_business_profile_image_shape_enabled': false,
    'c9s_tweet_anatomy_moderator_badge_enabled': true,
    'commerce_android_shop_module_enabled': false,
    'communities_web_enable_tweet_community_results_fetch': true,
    'creator_subscriptions_quote_tweet_preview_enabled': false,
    'creator_subscriptions_subscription_count_enabled': false,
    'creator_subscriptions_tweet_preview_api_enabled': true,
    'freedom_of_speech_not_reach_fetch_enabled': true,
    'graphql_is_translatable_rweb_tweet_is_translatable_enabled': true,
    'grok_android_analyze_trend_fetch_enabled': false,
    'grok_translations_community_note_auto_translation_is_enabled': false,
    'grok_translations_community_note_translation_is_enabled': false,
    'grok_translations_post_auto_translation_is_enabled': false,
    'grok_translations_timeline_user_bio_auto_translation_is_enabled': false,
    'hidden_profile_likes_enabled': false,
    'highlights_tweets_tab_ui_enabled': false,
    'immersive_video_status_linkable_timestamps': false,
    'interactive_text_enabled': false,
    'longform_notetweets_consumption_enabled': true,
    'longform_notetweets_inline_media_enabled': true,
    'longform_notetweets_richtext_consumption_enabled': true,
    'longform_notetweets_rich_text_read_enabled': true,
    'mobile_app_spotlight_module_enabled': false,
    'payments_enabled': false,
    'post_ctas_fetch_enabled': true,
    'premium_content_api_read_enabled': false,
    'profile_label_improvements_pcf_label_in_post_enabled': true,
    'profile_label_improvements_pcf_label_in_profile_enabled': false,
    'responsive_web_edit_tweet_api_enabled': true,
    'responsive_web_enhance_cards_enabled': false,
    'responsive_web_graphql_exclude_directive_enabled': true,
    'responsive_web_graphql_skip_user_profile_image_extensions_enabled': false,
    'responsive_web_graphql_timeline_navigation_enabled': true,
    'responsive_web_grok_analysis_button_from_backend': true,
    'responsive_web_grok_analyze_button_fetch_trends_enabled': false,
    'responsive_web_grok_analyze_post_followups_enabled': true,
    'responsive_web_grok_annotations_enabled': true,
    'responsive_web_grok_community_note_auto_translation_is_enabled': false,
    'responsive_web_grok_image_annotation_enabled': true,
    'responsive_web_grok_imagine_annotation_enabled': true,
    'responsive_web_grok_share_attachment_enabled': true,
    'responsive_web_grok_show_grok_translated_post': false,
    'responsive_web_jetfuel_frame': true,
    'responsive_web_media_download_video_enabled': false,
    'responsive_web_profile_redirect_enabled': false,
    'responsive_web_text_conversations_enabled': false,
    'responsive_web_twitter_article_notes_tab_enabled': false,
    'responsive_web_twitter_article_tweet_consumption_enabled': true,
    'responsive_web_twitter_blue_verified_badge_is_enabled': true,
    'rweb_lists_timeline_redesign_enabled': true,
    'rweb_tipjar_consumption_enabled': true,
    'rweb_video_screen_enabled': false,
    'rweb_video_timestamps_enabled': false,
    'spaces_2022_h2_clipping': true,
    'spaces_2022_h2_spaces_communities': true,
    'standardized_nudges_misinfo': true,
    'subscriptions_feature_can_gift_premium': false,
    'subscriptions_verification_info_enabled': true,
    'subscriptions_verification_info_is_identity_verified_enabled': false,
    'subscriptions_verification_info_reason_enabled': true,
    'subscriptions_verification_info_verified_since_enabled': true,
    'super_follow_badge_privacy_enabled': false,
    'super_follow_exclusive_tweet_notifications_enabled': false,
    'super_follow_tweet_api_enabled': false,
    'super_follow_user_api_enabled': false,
    'tweet_awards_web_tipping_enabled': false,
    'tweet_with_visibility_results_prefer_gql_limited_actions_policy_enabled': true,
    'tweetypie_unmention_optimization_enabled': false,
    'unified_cards_ad_metadata_container_dynamic_card_content_query_enabled': false,
    'unified_cards_destination_url_params_enabled': false,
    'verified_phone_label_enabled': false,
    'vibe_api_enabled': false,
    'view_counts_everywhere_api_enabled': true,
    'hidden_profile_subscriptions_enabled': false
  };

  static Map<String, String> defaultFeaturesUnauthenticated = {
    'creator_subscriptions_tweet_preview_api_enabled': 'true',
    'c9s_tweet_anatomy_moderator_badge_enabled': 'true',
    'tweetypie_unmention_optimization_enabled': 'true',
    'responsive_web_edit_tweet_api_enabled': 'true',
    'graphql_is_translatable_rweb_tweet_is_translatable_enabled': 'true',
    'view_counts_everywhere_api_enabled': 'true',
    'longform_notetweets_consumption_enabled': 'true',
    'responsive_web_twitter_article_tweet_consumption_enabled': 'true',
    'tweet_awards_web_tipping_enabled': 'false',
    'freedom_of_speech_not_reach_fetch_enabled': 'true',
    'standardized_nudges_misinfo': 'true',
    'tweet_with_visibility_results_prefer_gql_limited_actions_policy_enabled': 'true',
    'rweb_video_timestamps_enabled': 'true',
    'longform_notetweets_rich_text_read_enabled': 'true',
    'longform_notetweets_inline_media_enabled': 'true',
    'responsive_web_graphql_exclude_directive_enabled': 'true',
    'verified_phone_label_enabled': 'false',
    'responsive_web_graphql_skip_user_profile_image_extensions_enabled': 'false',
    'responsive_web_graphql_timeline_navigation_enabled': 'true',
    'responsive_web_enhance_cards_enabled': 'false'
  };

  static Map<String, String> gqlFeatures = {
    'android_graphql_skip_api_media_color_palette': 'false',
    'unified_cards_ad_metadata_container_dynamic_card_content_query_enabled': 'false',
    'verified_phone_label_enabled': 'false',
    'vibe_api_enabled': 'false',
    'view_counts_everywhere_api_enabled': 'false',
    'premium_content_api_read_enabled': 'false',
    'communities_web_enable_tweet_community_results_fetch': 'false',
    'responsive_web_jetfuel_frame': 'false',
    'responsive_web_grok_analyze_button_fetch_trends_enabled': 'false',
    'responsive_web_grok_image_annotation_enabled': 'false',
    'rweb_tipjar_consumption_enabled': 'false',
    'profile_label_improvements_pcf_label_in_post_enabled': 'false',
    'creator_subscriptions_quote_tweet_preview_enabled': 'false',
    'c9s_tweet_anatomy_moderator_badge_enabled': 'false',
    'responsive_web_grok_analyze_post_followups_enabled': 'false',
    'rweb_video_timestamps_enabled': 'false',
    'responsive_web_grok_share_attachment_enabled': 'false',
    'articles_preview_enabled': 'false',
    'immersive_video_status_linkable_timestamps': 'false',
    'articles_api_enabled': 'false',
    'responsive_web_grok_analysis_button_from_backend': 'false'
  };

  static const Map<String, bool> profileFeatures = {
    "creator_subscriptions_tweet_preview_api_enabled": true,
    "hidden_profile_subscriptions_enabled": true,
    "highlights_tweets_tab_ui_enabled": true,
    "profile_label_improvements_pcf_label_in_post_enabled": true,
    "responsive_web_graphql_timeline_navigation_enabled": true,
    "responsive_web_profile_redirect_enabled": true,
    "responsive_web_twitter_article_notes_tab_enabled": true,
    "rweb_tipjar_consumption_enabled": false,
    "subscriptions_feature_can_gift_premium": false,
    "subscriptions_verification_info_is_identity_verified_enabled": true,
    "subscriptions_verification_info_verified_since_enabled": true,
    "verified_phone_label_enabled": false,
  };

  static const Map<String, bool> timelineFeatures = {
    "articles_preview_enabled": true,
    "c9s_tweet_anatomy_moderator_badge_enabled": true,
    "communities_web_enable_tweet_community_results_fetch": true,
    "content_disclosure_ai_generated_indicator_enabled": true,
    "content_disclosure_indicator_enabled": true,
    "creator_subscriptions_tweet_preview_api_enabled": true,
    "freedom_of_speech_not_reach_fetch_enabled": true,
    "graphql_is_translatable_rweb_tweet_is_translatable_enabled": true,
    "longform_notetweets_consumption_enabled": true,
    "longform_notetweets_inline_media_enabled": false,
    "longform_notetweets_rich_text_read_enabled": true,
    "post_ctas_fetch_enabled": true,
    "premium_content_api_read_enabled": false,
    "profile_label_improvements_pcf_label_in_post_enabled": true,
    "responsive_web_edit_tweet_api_enabled": true,
    "responsive_web_enhance_cards_enabled": false,
    "responsive_web_graphql_timeline_navigation_enabled": true,
    "responsive_web_grok_analysis_button_from_backend": true,
    "responsive_web_grok_analyze_button_fetch_trends_enabled": false,
    "responsive_web_grok_analyze_post_followups_enabled": true,
    "responsive_web_grok_annotations_enabled": true,
    "responsive_web_grok_community_note_auto_translation_is_enabled": true,
    "responsive_web_grok_image_annotation_enabled": true,
    "responsive_web_grok_imagine_annotation_enabled": true,
    "responsive_web_grok_share_attachment_enabled": true,
    "responsive_web_grok_show_grok_translated_post": true,
    "responsive_web_jetfuel_frame": true,
    "responsive_web_jetfuel_supplementary_frame_enabled": false,
    "responsive_web_made_on_x_label_enabled": false,
    "responsive_web_nested_quote_preview_enabled": true,
    "responsive_web_profile_redirect_enabled": true,
    "responsive_web_twitter_article_tweet_consumption_enabled": true,
    "rweb_cashtags_composer_attachment_enabled": true,
    "rweb_cashtags_enabled": true,
    "rweb_conversational_replies_downvote_enabled": false,
    "rweb_tipjar_consumption_enabled": false,
    "rweb_sports_post_context_enabled": false,
    "rweb_video_screen_enabled": false,
    "standardized_nudges_misinfo": true,
    "tweet_with_visibility_results_prefer_gql_limited_actions_policy_enabled": true,
    "verified_phone_label_enabled": false,
    "view_counts_everywhere_api_enabled": true,
    "x_elections_post_context_enabled": true,
  };

  static Future<Profile> getProfileById(String id) async {
    var uri = Uri.https('twitter.com', '/i/api/graphql/Qs44y3K0SXxItjNi6mUFQA/UserByRestId', {
      'variables': jsonEncode({
        'userId': id,
        'withHighlightedLabel': true,
        'withSafetyModeUserFields': true,
        'withSuperFollowsUserFields': true
      }),
      'features': jsonEncode(profileFeatures)
    });

    return _getProfile(uri);
  }

  static Future<Profile> getProfileByScreenName(String screenName) async {
    if (screenName.startsWith('@')) {
      screenName = screenName.substring(1);
    }
    var uri = Uri.https('x.com', '/i/api/graphql/AMIBMjtxEEATh4z8V9GtRg/UserByScreenName', {
      'variables': jsonEncode({
        'screen_name': screenName,
        'withGrokTranslatedBio': true
      }),
      'features': jsonEncode(profileFeatures),
      'fieldToggles': jsonEncode({"withPayments": false, "withAuxiliaryUserLabels": true})
    });

    return _getProfile(uri, allowAuthenticated: true);
  }

  static Future<Profile> _getProfile(Uri uri, {bool allowAuthenticated = false}) async {
    var response = await (allowAuthenticated ? _twitterApiAllowUnauthenticated.client.get(uri) : _twitterApi.client.get(uri));
    if (response.body.isEmpty) {
      throw TwitterError(code: 0, message: 'Response is empty', uri: uri.toString());
    }
    //print('*** _getProfile'); // TODO remove
    //_printAll2(response.body); // TODO remove
    var content = jsonDecode(response.body) as Map<String, dynamic>;

    var hasErrors = content.containsKey('errors');
    if (hasErrors && content['errors'] != null) {
      var errors = List.from(content['errors']);
      if (errors.isEmpty) {
        throw TwitterError(code: 0, message: 'Unknown error', uri: uri.toString());
      } else {
        throw TwitterError(code: errors.first['code'], message: errors.first['message'], uri: uri.toString());
      }
    }

    var result = content['data']?['user']?['result'];
    if (result == null) {
      throw TwitterError(uri: uri.toString(), code: 50, message: L10n.current.user_not_found);
    }

    var resultType = result['__typename'];
    if (resultType != null) {
      switch (resultType) {
        case 'UserUnavailable':
          var code = result['reason'];
          if (code == 'Suspended') {
            throw TwitterError(code: 63, message: result['reason'], uri: uri.toString());
          } else {
            throw TwitterError(code: -1, message: result['reason'], uri: uri.toString());
          }
        case 'User':
          // This means everything's fine
          break;
        default:
          // an error happened
          break;
      }
    }

    var user = UserWithExtra.fromJson(
        {...result['legacy'], 'id_str': result['rest_id'], 'ext_is_blue_verified': result['is_blue_verified']});
    var pins = List<String>.from(result['legacy']['pinned_tweet_ids_str'] ?? []);

    return Profile(user, pins);
  }

  static Future<PaginatedUsers> friendsList(String userId, int count, {String? cursor}) async {
    final uri = Uri.https('x.com', '/i/api/graphql/XRzHZz4sLnhSgz55WGMCbg/Following', {
      "variables": jsonEncode({"userId": userId, "count": count, "cursor": cursor, "includePromotedContent": false, "withGrokTranslatedBio": false}),
      "features": jsonEncode({
        "rweb_video_screen_enabled": false,
        "rweb_cashtags_enabled": true,
        "profile_label_improvements_pcf_label_in_post_enabled": true,
        "responsive_web_profile_redirect_enabled": false,
        "rweb_tipjar_consumption_enabled": false,
        "verified_phone_label_enabled": false,
        "creator_subscriptions_tweet_preview_api_enabled": true,
        "responsive_web_graphql_timeline_navigation_enabled": true,
        "responsive_web_graphql_skip_user_profile_image_extensions_enabled": false,
        "premium_content_api_read_enabled": false,
        "communities_web_enable_tweet_community_results_fetch": true,
        "c9s_tweet_anatomy_moderator_badge_enabled": true,
        "responsive_web_grok_analyze_button_fetch_trends_enabled": false,
        "responsive_web_grok_analyze_post_followups_enabled": true,
        "rweb_cashtags_composer_attachment_enabled": true,
        "responsive_web_jetfuel_frame": true,
        "responsive_web_grok_share_attachment_enabled": true,
        "responsive_web_grok_annotations_enabled": true,
        "articles_preview_enabled": true,
        "responsive_web_edit_tweet_api_enabled": true,
        "rweb_conversational_replies_downvote_enabled": false,
        "graphql_is_translatable_rweb_tweet_is_translatable_enabled": true,
        "view_counts_everywhere_api_enabled": true,
        "longform_notetweets_consumption_enabled": true,
        "responsive_web_twitter_article_tweet_consumption_enabled": true,
        "content_disclosure_indicator_enabled": true,
        "content_disclosure_ai_generated_indicator_enabled": true,
        "responsive_web_grok_show_grok_translated_post": true,
        "responsive_web_grok_analysis_button_from_backend": true,
        "post_ctas_fetch_enabled": false,
        "freedom_of_speech_not_reach_fetch_enabled": true,
        "standardized_nudges_misinfo": true,
        "tweet_with_visibility_results_prefer_gql_limited_actions_policy_enabled": true,
        "longform_notetweets_rich_text_read_enabled": true,
        "longform_notetweets_inline_media_enabled": false,
        "responsive_web_grok_image_annotation_enabled": true,
        "responsive_web_grok_imagine_annotation_enabled": true,
        "responsive_web_grok_community_note_auto_translation_is_enabled": true,
        "responsive_web_enhance_cards_enabled": false
      })
    });

    return _twitterApi.client.get(uri).then((response) {
      var users = PaginatedUsers()..users = [];
      dynamic instructions =
          jsonDecode(response.body)?["data"]?["user"]?["result"]?["timeline"]?["timeline"]?["instructions"];
      for (final instruction in instructions) {
        if (instruction["type"] != "TimelineAddEntries" || instruction["entries"] == null) continue;
        for (final entry in instruction["entries"]) {
          // Extract cursor from entries
          final entryId = entry["entryId"] as String? ?? "";
          if (entryId.startsWith("cursor-bottom")) {
            final cursorValue = entry["content"]?["value"];
            if (cursorValue != null) {
              users.cursor = cursorValue.toString();
            }
            continue;
          }
          
          final userResult = entry["content"]?["itemContent"]?["user_results"]?["result"];
          if (userResult == null) continue;
          var user = UserWithExtra()
            ..screenName = userResult["core"]?["screen_name"]
            ..name = userResult["core"]?["name"]
            ..profileImageUrlHttps = userResult["avatar"]?["image_url"]
            ..verified = userResult["is_blue_verified"]
            ..createdAt = convertTwitterDateTime(userResult["core"]?["created_at"])
            ..idStr = userResult["rest_id"];
          users.users!.add(user);
        }
      }
      return users;
    });
  }

  static Future<Follows> getProfileFollows(String screenName, String type, {String? cursor, int? count = 200}) async {
    var useAuthenticated = TwitterAccount.hasAccountAvailable();
    var service = useAuthenticated
        ? _twitterApi.userService
        : _twitterApiAllowUnauthenticated.userService;
    String? id;
    if (type == "following") {
      id = (await getProfileByScreenName(screenName)).user.idStr;
    }
    
    if (type == 'following') {
      var paginatedUsers = await friendsList(id!, count!, cursor: cursor);
      return Follows(
          cursorBottom: paginatedUsers.cursor,
          cursorTop: null,
          users: paginatedUsers.users ?? []);
    }
    
    // For followers list
    var followersResponse = await service.followersList(screenName: screenName, cursor: cursor != null ? int.tryParse(cursor) : null, count: count, skipStatus: true);
    return Follows(
        cursorBottom: followersResponse.nextCursorStr,
        cursorTop: followersResponse.previousCursorStr,
        users: followersResponse.users?.map((e) => UserWithExtra.fromJson(e.toJson())).toList() ?? []);
  }

  static List<TweetChain> createTweetChains(List<dynamic> addEntries) {
    List<TweetChain> replies = [];

    for (var entry in addEntries) {
      var entryId = entry['entryId'] as String;
      if (entryId.startsWith('tweet-')) {
        if (entry['content']['itemContent']['promotedMetadata'] == null) {
          var result = entry['content']['itemContent']['tweet_results']?['result'];

          if (result != null) {
            if (result['rest_id'] != null || result['tweet'] != null) {
              result = result['rest_id'] != null ? result : result['tweet'];
              replies.add(TweetChain(id: result['rest_id'], tweets: [TweetWithCard.fromGraphqlJson(result)], isPinned: false));
            }
            else {
              replies.add(TweetChain(id: entryId.substring(6), tweets: [TweetWithCard.tombstone({})], isPinned: false));
            }
          } else {
            replies.add(TweetChain(id: entryId.substring(6), tweets: [TweetWithCard.tombstone({})], isPinned: false));
          }
        }
      }

      if (entryId.startsWith('cursor-bottom') || entryId.startsWith('cursor-showMore')) {
        // TODO: Use as the "next page" cursor
      }

      if (entryId.startsWith('conversationthread')) {
        List<TweetWithCard> tweets = [];

        // TODO: This is missing tombstone support
        for (var item in entry['content']['items']) {
          var itemType = item['item']?['itemContent']?['itemType'];
          if (itemType == 'TimelineTweet') {
            if (item['item']['itemContent']['promotedMetadata'] == null) {
              var result = item['item']['itemContent']['tweet_results']?['result'];
              if (result != null) {
                if (result['rest_id'] != null || result['tweet'] != null) {
                  tweets.add(TweetWithCard.fromGraphqlJson(result['rest_id'] != null ? result : result['tweet']));
                } else {
                  tweets.add(TweetWithCard.tombstone({}));
                }
              } else {
                tweets.add(TweetWithCard.tombstone({}));
              }
            }
          }
        }

        // TODO: There must be a better way of getting the conversation ID
        replies.add(TweetChain(id: entryId.replaceFirst('conversationthread-', ''), tweets: tweets, isPinned: false));
      }
    }

    return replies;
  }

  static Future<TweetStatus> getTweetRes(String id) async {
    var variables = {
      'tweetId': id,
      'withCommunity': false,
      'includePromotedContent': false,
      'withVoice': false
    };
    var response = await _twitterApiAllowUnauthenticated.client.get(Uri.https('api.x.com', '/graphql/pq4JqttrkAz73WE6s2yUqg/TweetResultByRestId', {
      'variables': jsonEncode(variables),
      'features': jsonEncode(defaultFeaturesUnauthenticated),
    }));
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    var result = json.decode(response.body);
    Map<String,dynamic>? tweetResult = result?['data']?['tweetResult']?['result'];
    if (tweetResult?.isEmpty ?? true) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    TweetWithCard twc = TweetWithCard.fromGraphqlJson(tweetResult!);
    TweetChain tc = TweetChain(id: id, tweets: [twc], isPinned: false);
    return TweetStatus(chains: [tc], cursorBottom: null, cursorTop: null);
  }

  static Future<TweetStatus> getTweet(String id, {String? cursor}) async {
    if (!TwitterAccount.hasAccountAvailable()) {
      return getTweetRes(id);
    }
    var variables = {
      'focalTweetId': id,
      //'referrer': 'tweet',
      //'with_rux_injections': false,
      'includePromotedContent': false,
      //'withCommunity': true,
      'withQuickPromoteEligibilityTweetFields': false,
      'includeHasBirdwatchNotes': false,
      'withBirdwatchNotes': false,
      'withVoice': false,
      'withV2Timeline': true
    };

    if (cursor != null) {
      variables['cursor'] = cursor;
    }

    var response = await _twitterApi.client.get(Uri.https('api.x.com', '/graphql/3XDB26fBve-MmjHaWTUZxA/TweetDetail', {
      'variables': jsonEncode(variables),
      'features': jsonEncode(defaultFeatures),
    }));
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    var result = json.decode(response.body);

    var instructions = List.from(result?['data']?['threaded_conversation_with_injections_v2']?['instructions'] ?? []);
    if (instructions.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var addEntriesInstructions = instructions.firstWhereOrNull((e) => e['type'] == 'TimelineAddEntries');
    if (addEntriesInstructions == null) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var addEntries = List.from(addEntriesInstructions['entries']);
    var repEntries = List.from(instructions.where((e) => e['type'] == 'TimelineReplaceEntry'));

    // TODO: Could this use createUnconversationedChains at some point?
    var chains = createTweetChains(addEntries);

    String? cursorBottom = getCursor(addEntries, repEntries, 'cursor-bottom', 'Bottom');
    String? cursorTop = getCursor(addEntries, repEntries, 'cursor-top', 'Top');

    return TweetStatus(chains: chains, cursorBottom: cursorBottom, cursorTop: cursorTop);
  }

  static Future<TweetStatus> searchTweetsGraphql(String query, bool includeReplies, {int limit = 25, String? cursor, bool leanerFeeds = false, bool trending = false, RateFetchContext? fetchContext}) async {
    var variables = {
      "rawQuery": query,
      "count": limit.toString(),
      "product": trending ? 'Top' : 'Latest',
      "querySource": "typed_query",
      "withDownvotePerspective": false,
      "withReactionsMetadata": false,
      "withReactionsPerspective": false,
      "withGrokTranslatedBio": trending,
    };

    if (cursor != null) {
      variables['cursor'] = cursor;
    }

    var uri = Uri.https('x.com', graphqlSearchTimelineUriPath, {
      'variables': jsonEncode(variables),
      'features': jsonEncode(timelineFeatures)
    });

    var response = await (_twitterApi.client as _SquawkerTwitterClient).getWithRateFetchCtx(uri, fetchContext: fetchContext);
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    var result = json.decode(response.body);

    var timeline = result?['data']?['search_by_raw_query']?['search_timeline'];
    if (timeline == null) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    return createUnconversationedChainsGraphql(timeline, 'tweet', [], includeReplies, leanerFeeds);
  }

  static Future<TweetStatus> searchTweets(String query, bool includeReplies, {int limit = 25, String? cursor, String? cursorType, bool leanerFeeds = false, RateFetchContext? fetchContext}) async {
    var queryParameters = {
      'q': query,
      'count': limit.toString(),
      'tweet_mode': 'extended',
      'skip_status': '1',
      'include_entities': '1',
      'include_user_entities': '1',
      'include_can_media_tag': '1',
      'include_ext_is_blue_verified': '1',
      'include_ext_media_availability': '1',
      'include_ext_alt_text': '1',
      'include_quote_count': '1',
      'include_reply_count': '1',
      'simple_quoted_tweet': '1',
      'send_error_codes': '1',
      'tweet_search_mode': 'live',
    };
    if (!leanerFeeds) {
      queryParameters['cards_platform'] = 'Web-12';
      queryParameters['include_cards'] = '1';
    }

    if (cursor != null && cursorType != null) {
      if (cursorType == 'cursor_bottom') {
        queryParameters['max_id'] = cursor;
      }
      else { // cursorType == 'top'
        queryParameters['since_id'] = cursor;
      }
    }

    var response = await (_twitterApi.client as _SquawkerTwitterClient).getWithRateFetchCtx(Uri.https('api.x.com', searchTweetsUriPath, queryParameters), fetchContext: fetchContext);
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    var result = json.decode(response.body);

    var tweets = result['statuses'];

    if (tweets == null || tweets.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var tweetChains = _createTweetsChains(tweets, includeReplies);

    String? cursorBottom = result['search_metadata']?['since_id_str'];
    if (cursorBottom == null || cursorBottom == '0') {
      String? cursorBottomNextRes = result['search_metadata']?['next_results'];
      if (cursorBottomNextRes != null) {
        RegExpMatch? m = RegExp('max_id=(.+?)&').firstMatch(cursorBottomNextRes);
        cursorBottom = m?.group(1);
      }
    }
    String? cursorTop = result['search_metadata']?['max_id_str'];

    return TweetStatus(chains: tweetChains, cursorBottom: cursorBottom, cursorTop: cursorTop);
  }

  static List<TweetChain> _createTweetsChains(List<dynamic> tweets, bool includeReplies) {
    var tweetMap = <String, TweetWithCard>{};

    for (var tweetData in tweets) {
      var tweet = _fromCardJsonLegacy(tweetData);

      if (!includeReplies && tweet.inReplyToStatusIdStr != null) {
        // Exclude replies
        continue;
      }

      tweetMap[tweet.idStr!] = tweet;
    }

    var chains = <TweetChain>[];

    for (var tweet in tweetMap.values) {
      var chainId = tweet.conversationIdStr ?? tweet.idStr!;
      var chainExists = chains.any((chain) => chain.id == chainId);

      if (chainExists) {
        // Add tweet to existing chain
        var existingChain = chains.firstWhere((chain) => chain.id == chainId);
        existingChain.tweets.add(tweet);
      } else {
        // Create new chain
        chains.add(TweetChain(id: chainId, tweets: [tweet], isPinned: false));
      }
    }

    return chains;
  }

  static TweetWithCard _fromCardJsonLegacy(Map<String,dynamic> tweetData) {
    var tweet = TweetWithCard.fromJson(tweetData);

    var quotedStatusMap = tweetData['quoted_status'];
    if (quotedStatusMap != null) {
      TweetWithCard quotedStatus = _fromCardJsonLegacy(quotedStatusMap);
      tweet.quotedStatus = quotedStatus;
      tweet.quotedStatusWithCard = quotedStatus;
    }
    var retweetedStatusMap = tweetData['retweeted_status'];
    if (retweetedStatusMap != null) {
      TweetWithCard retweetedStatus = _fromCardJsonLegacy(retweetedStatusMap);
      tweet.retweetedStatus = retweetedStatus;
      tweet.retweetedStatusWithCard = retweetedStatus;
    }

    return tweet;
  }

  static Future<SearchStatus<UserWithExtra>> searchUsers(String query, {int limit = 25, int? page}) async {
    var queryParameters = {
      'count': limit.toString(),
      'q': query
    };

    if (page != null) {
      queryParameters['page'] = page.toString();
    }

    var response = await _twitterApi.client.get(Uri.https('api.x.com', '/1.1/users/search.json', queryParameters));
    if (response.body.isEmpty) {
      return SearchStatus(items: []);
    }

    List result = json.decode(response.body);
    if (result.isEmpty) {
      return SearchStatus(items: []);
    }

    List<UserWithExtra> users = result.map((e) => UserWithExtra.fromJson(e)).toList();

    return SearchStatus(items: users);
  }

  static Future<SearchStatus<UserWithExtra>> searchUsersGraphql(String query, {int limit = 25, String? cursor}) async {
    var variables = {
      "rawQuery": query,
      "count": limit.toString(),
      "product": 'People',
      "querySource": "typed_query",
      "withDownvotePerspective": false,
      "withReactionsMetadata": false,
      "withReactionsPerspective": false,
      "withGrokTranslatedBio": true,
    };

    if (cursor != null) {
      variables['cursor'] = cursor;
    }

    var uri = Uri.https('x.com', graphqlSearchTimelineUriPath, {
      'variables': jsonEncode(variables),
      'features': jsonEncode(timelineFeatures)
    });

    var response = await _twitterApi.client.get(uri);
    if (response.body.isEmpty) {
      return SearchStatus(items: []);
    }

    var result = json.decode(response.body);
    if (result.isEmpty) {
      return SearchStatus(items: []);
    }

    List instructions = List.from(result?['data']?['search_by_raw_query']?['search_timeline']?['timeline']?['instructions'] ?? []);
    if (instructions.isEmpty) {
      return SearchStatus(items: []);
    }
    List addEntries = List.from(instructions.firstWhere((e) => e['type'] == 'TimelineAddEntries', orElse: () => null)?['entries'] ?? []);
    if (addEntries.isEmpty) {
      return SearchStatus(items: []);
    }

    List<UserWithExtra> users = addEntries.where((entry) => entry['entryId']?.startsWith('user-')).where((entry) => entry['content']?['itemContent']?['user_results']?['result'] != null).map((entry) {
      var res = entry['content']['itemContent']['user_results']['result'];
      return UserWithExtra.fromJson({...(res['legacy'] ?? {}), ...(res['core'] ?? {}), 'id_str': res['rest_id'], 'ext_is_blue_verified': res['is_blue_verified']});
    }).toList();

    String? cursorBottom = addEntries.firstWhereOrNull((entry) => entry['entryId']?.startsWith('cursor-bottom-'))?['content']?['value'];

    return SearchStatus(items: users, cursorBottom: cursorBottom);
  }

  static Future<List<TrendLocation>> getTrendLocations() async {
    var result = await _cache.getOrCreateAsJSON('trends.locations', const Duration(days: 2), () async {
      var locations = await _twitterApiAllowUnauthenticated.trendsService.available();

      return jsonEncode(locations.map((e) => e.toJson()).toList());
    });

    return List.from(jsonDecode(result)).map((e) => TrendLocation.fromJson(e)).toList(growable: false);
  }

  static Future<List<Trends>> getTrends(int location) async {
    var result = await _cache.getOrCreateAsJSON('trends.$location', const Duration(minutes: 2), () async {
      var trends = await _twitterApiAllowUnauthenticated.trendsService.place(id: location);

      return jsonEncode(trends.map((e) => e.toJson()).toList());
    });

    return List.from(jsonDecode(result)).map((e) => Trends.fromJson(e)).toList(growable: false);
  }

  // profile's tweets with unauthenticated access
  static Future<TweetStatus> getUserTweets(String id, String type, List<String> pinnedTweets,
      {int count = 10, bool includeReplies = true}) async {
    var variables = {
      'userId': id,
      'count': count.toString(),
      'includePromotedContent': true,
      'withQuickPromoteEligibilityTweetFields': true,
      'withVoice': true,
      'withV2Timeline': true
    };
    var response = await _twitterApiAllowUnauthenticated.client.get(Uri.https('api.x.com', '/graphql/WmvfySbQ0FeY1zk4HU_5ow/UserTweets', {
      'variables': jsonEncode(variables),
      'features': jsonEncode(defaultFeaturesUnauthenticated)
    }));
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    var result = json.decode(response.body);
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    return createProfileUnconversationedChainsGraphql(result, pinnedTweets, includeReplies);
  }

  static Future<TweetStatus> getTweets(String id, String type, List<String> pinnedTweets,
      {int count = 10, String? cursor, bool includeReplies = true}) async {
    var query = {
      ...defaultParams,
      'include_tweet_replies': includeReplies ? '1' : '0',
      'count': count.toString(),
    };

    if (cursor != null) {
      query['cursor'] = cursor;
    }

    var response = await _twitterApi.client.get(Uri.https('api.x.com', '/2/timeline/$type/$id.json', query));
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var result = json.decode(response.body);
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }
    return createUnconversationedChains(result, 'tweet', 'homeConversation', pinnedTweets, includeReplies);
  }

  /*
  static void _printAll(String data) {
    int cnt = 0;
    int totLen = 0;
    while (cnt < data.length) {
      int len = data.length - cnt;
      if (len < 0) len = 0;
      len = m.min(len, 1024);
      if (len > 0) print(data.substring(cnt, cnt + len));
      totLen += len;
      cnt += 1024;
    }
    if (totLen < data.length) {
      print(data.substring(totLen));
    }
  }
  */

  static void _printAll2(String data) {
    //debugPrint(data, wrapWidth: 4096);
    log(data);
  }

  static Future<TweetStatus> getUserWithProfileGraphql(String id, String type, List<String> pinnedTweets,
      {int count = 10, String? cursor, bool includeReplies = true}) async {
    Map<String,dynamic> variables = {
      "count": count.toString(),
    };

    if (cursor != null) {
      variables['cursor'] = cursor;
    }

    Uri uri;

    if (type == 'profile') {
      if (includeReplies) {
        variables['userId'] = id;
        variables['includePromotedContent'] = false;
        variables['withVoice'] = true;
        variables['withCommunity'] = true;
        // i/api/graphql/U21eghOo40F4jvBsSyMrsQ/UserTweetsAndReplies
        // i/api/graphql/BDX77Xzqypdt11-mDfgdpQ/UserWithProfileTweetsAndRepliesQueryV2
        //
        uri = Uri.https('x.com', 'i/api/graphql/kkaJ0Mf34PZVarrxzLihjg/UserTweetsAndReplies', {
          'variables': jsonEncode(variables),
          'features': jsonEncode(defaultFeatures),
          'fieldToggles': jsonEncode({'withArticlePlainText': false})
        });
      }
      else {
        // Note: UserTweets works better than UserWithProfileTweetsQueryV2 (used in Nitter) for parsing the result
        // TODO more analyse needed for the parsing problem
        // variables['rest_id'] = id;
        variables['userId'] = id;
        variables['includePromotedContent'] = false;
        variables['withV2Timeline'] = true;
        variables['withVoice'] = true;
        variables["withQuickPromoteEligibilityTweetFields"] = true;
        // i/api/graphql/rIIwMe1ObkGh_ByBtTCtRQ/UserTweets
        // i/api/graphql/6QdSuZ5feXxOadEdXa4XZg/UserWithProfileTweetsQueryV2
        uri = Uri.https('x.com', 'i/api/graphql/rIIwMe1ObkGh_ByBtTCtRQ/UserTweets', {
          'variables': jsonEncode(variables),
          'features': jsonEncode(defaultFeatures),
          'fieldToggles': jsonEncode({'withArticlePlainText': false})
        });
      }
    }
    else { // type = 'media'
      variables['userId'] = id;
      variables['includePromotedContent'] = false;
      variables["withClientEventToken"] = false;
      variables["withBirdwatchNotes"] = false;
      variables['withVoice'] = true;
      // i/api/graphql/fswZGPS7zuksnISWCMvz3Q/UserMedia
      uri = Uri.https('x.com', 'i/api/graphql/36oKqyQ7E_9CmtONGjJRsA/UserMedia', {
        'variables': jsonEncode(variables),
        'features': jsonEncode(defaultFeatures),
        /*
        "fieldToggles": jsonEncode({"withAuxiliaryUserLabels": false,
          "withArticleRichContentState": false,})
        */
      });
    }

    var response = await _twitterApi.client.get(uri);
    if (response.body.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var result = json.decode(response.body);
    if (result.isEmpty) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    //print('*** getUserWithProfileGraphql'); // TODO remove
    //if (type == 'media') _printAll2(response.body); // TODO remove
    return createProfileUnconversationedChainsGraphql(result, pinnedTweets, includeReplies);
  }

  static String? getCursor(List<dynamic> addEntries, List<dynamic> repEntries, String legacyType, String type) {
    String? cursor;

    Map<String, dynamic>? cursorEntry;

    var isLegacyCursor = addEntries.any((element) => element['entryId'].startsWith('cursor'));
    if (isLegacyCursor) {
      cursorEntry = addEntries.firstWhere((e) => e['entryId'].contains(legacyType), orElse: () => null);
    } else {
      cursorEntry = addEntries
          .where((e) => e['entryId'].startsWith('sq-C'))
          .firstWhere((e) => e['content']['operation']['cursor']['cursorType'] == type, orElse: () => null);
    }

    if (cursorEntry != null) {
      var content = cursorEntry['content'];
      if (content.containsKey('value')) {
        cursor = content['value'];
      } else if (content.containsKey('operation')) {
        cursor = content['operation']['cursor']['value'];
      } else {
        cursor = content['itemContent']['value'];
      }
    } else {
      // Look for a "replaceEntry" with the cursor
      var cursorReplaceEntry = repEntries.firstWhere(
        (e) => e.containsKey('replaceEntry')
          ? e['replaceEntry']['entryIdToReplace'].contains(type)
          : e['entry']['content']['cursorType'].contains(type),
        orElse: () => null);

      if (cursorReplaceEntry != null) {
        cursor = cursorReplaceEntry.containsKey('replaceEntry')
            ? cursorReplaceEntry['replaceEntry']['entry']['content']['operation']['cursor']['value']
            : cursorReplaceEntry['entry']['content']['value'];
      }
    }

    return cursor;
  }

  static TweetStatus createProfileUnconversationedChainsGraphql(Map<String, dynamic> parentResult, List<String> pinnedTweets, bool includeReplies) {
    List instructions = List.from(parentResult['data']?['user_result']?['result']?['timeline_response']?['timeline']?['instructions'] ?? []);
    if (instructions.isEmpty) {
      instructions = List.from(parentResult['data']?['user']?['result']?['timeline_v2']?['timeline']?['instructions'] ?? []);
    }
    if (instructions.isEmpty) {
      instructions = List.from(parentResult['data']?['user']?['result']?['timeline']?['timeline']?['instructions'] ?? []);
    }
    if (instructions.isEmpty || !instructions.any((e) => e['__typename'] == 'TimelineAddEntries' || e['type'] == 'TimelineAddEntries' || e['__typename'] == 'TimelineAddToModule' || e['type'] == 'TimelineAddToModule')) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    List pinEntries = List.from(instructions.where((e) => e['__typename'] == 'TimelinePinEntry' || e['type'] == 'TimelinePinEntry'));
    List addEntries = List.from(instructions.firstWhere((e) => e['__typename'] == 'TimelineAddEntries' || e['type'] == 'TimelineAddEntries', orElse: () => {})['entries'] ?? []);
    List addModEntries = List.from(instructions.firstWhere((e) => e['__typename'] == 'TimelineAddToModule' || e['type'] == 'TimelineAddToModule', orElse: () => {})['moduleItems'] ?? []);
    //print('*** pinEntries.length=${pinEntries.length}, addEntries.length=${addEntries.length}'); // TODO remove

    List<TweetChain> chains = [];

    for (Map<String, dynamic> pinEntry in pinEntries) {
      Map<String, dynamic>? result = pinEntry["entry"]?["content"]?["content"]?["tweetResult"]?["result"];
      result ??= pinEntry["entry"]?["content"]?["itemContent"]?["tweet_results"]?["result"];
      result ??= pinEntry["entry"]?["content"]?["content"]?["tweet_results"]?["result"];
      if (result != null) {
        result = result['rest_id'] != null ? result : result['tweet'];
        if (result != null) {
          TweetWithCard tc = TweetWithCard.fromGraphqlJson(result);
          chains.add(TweetChain(id: result['rest_id'], tweets: [tc], isPinned: true));
        }
      }
    }

    String? cursorTop;
    String? cursorBottom;
    for (Map<String, dynamic> addEntry in addEntries) {
      String entryId = addEntry['entryId'] ?? (addEntry['entry_id'] ?? '');
      //print('*** entryId=$entryId'); // TODO remove
      if (entryId.startsWith('tweet-')) {
        Map<String, dynamic>? result = addEntry["content"]?["content"]?["tweetResult"]?["result"];
        result ??= addEntry["content"]?["itemContent"]?["tweet_results"]?["result"];
        result ??= addEntry["content"]?["content"]?["tweet_results"]?["result"];
        if (result != null) {
          result = result['rest_id'] != null ? result : result['tweet'];
          if (result != null) {
            //print('*** tweet- result.keys=[${result.keys.join(',')}]'); // TODO remove
            TweetWithCard tc = TweetWithCard.fromGraphqlJson(result);
            //tweets.add(tc);
            chains.add(TweetChain(id: result['rest_id'], tweets: [tc], isPinned: false));
          }
        }
      }
      else if (entryId.contains('-conversation-') || entryId.startsWith('homeConversation-')) {
        List<TweetWithCard> tweets = [];
        for (Map<String, dynamic> item in List.from(addEntry['content']?['items'] ?? [])) {
          Map<String, dynamic>? result = item['item']?['content']?['tweetResult']?['result'];
          result ??= item['item']?['itemContent']?['tweet_results']?['result'];
          result ??= item["item"]?["content"]?["tweet_results"]?["result"];
          if (result != null) {
            result = result['rest_id'] != null ? result : result['tweet'];
            if (result != null) {
              //print('*** -conversation- result.keys=[${result.keys.join(',')}]'); // TODO remove
              TweetWithCard tc = TweetWithCard.fromGraphqlJson(result);
              tweets.add(tc);
            }
          }
        }
        if (tweets.isNotEmpty) {
          chains.add(TweetChain(id: tweets[0].conversationIdStr!, tweets: tweets, isPinned: false));
        }
      }
      else if (entryId.startsWith('profile-grid-')) {
        for (Map<String, dynamic> item in List.from(addEntry['content']?['items'] ?? [])) {
          Map<String, dynamic>? result = item['item']?['content']?['tweetResult']?['result'];
          result ??= item['item']?['itemContent']?['tweet_results']?['result'];
          result ??= item["item"]?["content"]?["tweet_results"]?["result"];
          if (result != null) {
            result = result['rest_id'] != null ? result : result['tweet'];
            if (result != null) {
              //print('*** profile-grid- result.keys=[${result.keys.join(',')}]'); // TODO remove
              TweetWithCard tc = TweetWithCard.fromGraphqlJson(result);
              chains.add(TweetChain(id: result['rest_id'], tweets: [tc], isPinned: false));
            }
          }
        }
      }
      else if (entryId.startsWith('cursor-top-')) {
        cursorTop = addEntry['content']?['value'];
      }
      else if (entryId.startsWith('cursor-bottom-')) {
        cursorBottom = addEntry['content']?['value'];
      }
    }

    for (Map<String, dynamic> addModEntry in addModEntries) {
      String entryId = addModEntry['entryId'] ?? (addModEntry['entry_id'] ?? '');
      if (entryId.startsWith('profile-grid-')) {
        Map<String, dynamic>? result = addModEntry['item']?['content']?['tweetResult']?['result'];
        result ??= addModEntry['item']?['itemContent']?['tweet_results']?['result'];
        result ??= addModEntry["item"]?["content"]?["tweet_results"]?["result"];
        if (result != null) {
          result = result['rest_id'] != null ? result : result['tweet'];
          if (result != null) {
            //print('*** profile-grid- result.keys=[${result.keys.join(',')}]'); // TODO remove
            TweetWithCard tc = TweetWithCard.fromGraphqlJson(result);
            chains.add(TweetChain(id: result['rest_id'], tweets: [tc], isPinned: false));
          }
        }
      }
    }

    return TweetStatus(chains: chains, cursorBottom: cursorBottom, cursorTop: cursorTop);
  }

  static TweetStatus createUnconversationedChainsGraphql(Map<String, dynamic> result, String tweetIndicator,
      List<String> pinnedTweets, bool includeReplies, bool leanerFeeds) {
    var instructions = List.from(result['timeline']['instructions']);
    if (instructions.isEmpty || !instructions.any((e) => e['type'] == 'TimelineAddEntries')) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var addEntries = List.from(instructions.firstWhere((e) => e['type'] == 'TimelineAddEntries')['entries']);
    var repEntries = List.from(instructions.where((e) => e['type'] == 'TimelineReplaceEntry'));

    String? cursorBottom = getCursor(addEntries, repEntries, 'cursor-bottom', 'Bottom');
    String? cursorTop = getCursor(addEntries, repEntries, 'cursor-top', 'Top');

    var tweets = _createTweetsGraphql(tweetIndicator, addEntries, includeReplies, leanerFeeds);

    // First, get all the IDs of the tweets we need to display
    var tweetEntries = addEntries
        .where((e) => e['entryId'].contains(tweetIndicator))
        .sorted((a, b) => b['sortIndex'].compareTo(a['sortIndex']))
        .map((e) {var res = e['content']?['itemContent']?['tweet_results']?['result']; return res?['rest_id'] ?? res?['tweet']?['rest_id']; })
        .whereType<String>()
        .toList();

    Map<String, List<TweetWithCard>> conversations =
      tweets.values.where((e) => tweetEntries.contains(e.idStr)).groupBy((e) {
      if (e.conversationIdStr != null) {
        // Then group the tweets-to-display by their conversation ID
        return e.conversationIdStr;
      }

      return e.idStr;
    }).cast<String, List<TweetWithCard>>();

    List<TweetChain> chains = [];

    // Order all the conversations by newest first (assuming the ID is an incrementing key), and create a chain from them
    for (var conversation in conversations.entries.sorted((a, b) => b.key.compareTo(a.key))) {
      var chainTweets = conversation.value.sorted((a, b) => a.idStr!.compareTo(b.idStr!)).toList();

      chains.add(TweetChain(id: conversation.key, tweets: chainTweets, isPinned: false));
    }

    // If we want to show pinned tweets, add them before the chains that we already have
    if (pinnedTweets.isNotEmpty) {
      for (var id in pinnedTweets) {
        // It's possible for the pinned tweet to either not exist, or not be returned, so handle that
        if (tweets.containsKey(id)) {
          chains.insert(0, TweetChain(id: id, tweets: [tweets[id]!], isPinned: true));
        }
      }
    }

    return TweetStatus(chains: chains, cursorBottom: cursorBottom, cursorTop: cursorTop);
  }

  static TweetStatus createUnconversationedChains(Map<String, dynamic> result, String tweetIndicator, String conversationIndicator,
      List<String> pinnedTweets, bool includeReplies) {
    var instructions = List.from(result['timeline']['instructions']);
    if (instructions.isEmpty || !instructions.any((e) => e.containsKey('addEntries'))) {
      return TweetStatus(chains: [], cursorBottom: null, cursorTop: null);
    }

    var addEntries = List.from(instructions.firstWhere((e) => e.containsKey('addEntries'))['addEntries']['entries']);
    var repEntries = List.from(instructions.where((e) => e.containsKey('replaceEntry')));

    String? cursorBottom = getCursor(addEntries, repEntries, 'cursor-bottom', 'Bottom');
    String? cursorTop = getCursor(addEntries, repEntries, 'cursor-top', 'Top');

    var tweets = _createTweets(tweetIndicator, result, includeReplies);

    // First, get all the IDs of the tweets we need to display
    var tweetEntries = addEntries
      .where((e) => e['entryId'].contains(tweetIndicator) || e['entryId'].contains(conversationIndicator))
      .sorted((a, b) => b['sortIndex'].compareTo(a['sortIndex']))
      .map((e) {
        if (e['entryId'].contains(tweetIndicator)) {
          return [e];
        }
        else {
          return e['content']['timelineModule']['items'];
        }
      })
      .expand((e) => e)
      .map((e) {
        if (e['content'] != null) {
          return e['content']['item']['content']['tweet']['id'];
        }
        else {
          return e['item']['content']['tweet']['id'];
        }
      })
      .cast<String>()
      .toList();

    Map<String, List<TweetWithCard>> conversations =
      tweets.values.where((e) => tweetEntries.contains(e.idStr)).groupBy((e) {
      // TODO: I don't think a flag is the right way to handle this
      if (e.conversationIdStr != null) {
        // Then group the tweets-to-display by their conversation ID
        return e.conversationIdStr;
      }

      return e.idStr;
    }).cast<String, List<TweetWithCard>>();

    List<TweetChain> chains = [];

    // Order all the conversations by newest first (assuming the ID is an incrementing key), and create a chain from them
    for (var conversation in conversations.entries.sorted((a, b) => b.key.compareTo(a.key))) {
      var chainTweets = conversation.value.sorted((a, b) => b.idStr!.compareTo(a.idStr!)).toList();

      chains.add(TweetChain(id: conversation.key, tweets: chainTweets, isPinned: false));
    }

    // If we want to show pinned tweets, add them before the chains that we already have
    if (pinnedTweets.isNotEmpty) {
      for (var id in pinnedTweets) {
        // It's possible for the pinned tweet to either not exist, or not be returned, so handle that
        if (tweets.containsKey(id)) {
          chains.insert(0, TweetChain(id: id, tweets: [tweets[id]!], isPinned: true));
        }
      }
    }

    return TweetStatus(chains: chains, cursorBottom: cursorBottom, cursorTop: cursorTop);
  }

  static Future<List<UserWithExtra>> getUsers(Iterable<String> ids) async {
    // Split into groups of 100, as the API only supports that many at a time
    List<Future<List<UserWithExtra>>> futures = [];

    var groups = partition(ids, 100);
    for (var group in groups) {
      futures.add(_getUsersPage(group));
    }

    return (await Future.wait(futures)).expand((element) => element).toList();
  }

  static Future<List<UserWithExtra>> getUsersByScreenName(Iterable<String> screenNames) async {
    // Split into groups of 100, as the API only supports that many at a time
    List<Future<List<UserWithExtra>>> futures = [];

    var groups = partition(screenNames, 100);
    for (var group in groups) {
      futures.add(_getUsersPageByScreenName(group));
    }

    return (await Future.wait(futures)).expand((element) => element).toList();
  }

  static Future<List<UserWithExtra>> _getUsersPage(Iterable<String> ids) async {
    var response = await _twitterApiAllowUnauthenticated.client.get(Uri.https('api.x.com', '/1.1/users/lookup.json', {
      ...defaultParams,
      'user_id': ids.join(','),
    }));

    if (response.body.isEmpty) {
      return [];
    }

    var result = json.decode(response.body);

    return List.from(result).map((e) => UserWithExtra.fromJson(e)).toList(growable: false);
  }

  static Future<List<UserWithExtra>> _getUsersPageByScreenName(Iterable<String> screenNames) async {
    var response = await _twitterApiAllowUnauthenticated.client.get(Uri.https('api.x.com', '/1.1/users/lookup.json', {
      ...defaultParams,
      'screen_name': screenNames.join(','),
    }));

    var result = json.decode(response.body);

    return List.from(result).map((e) => UserWithExtra.fromJson(e)).toList(growable: false);
  }

  static Map<String, TweetWithCard> _createTweetsGraphql(
      String entryPrefix, List<dynamic> allTweets, bool includeReplies, bool leanerFeeds) {
    bool includeTweet(dynamic t) {
      // Exclude any items that aren't tweets
      if (!t['entryId'].startsWith(entryPrefix)) {
        return false;
      }

      if (t['content']['itemContent']['promotedMetadata'] != null) {
        return false;
      }

      if (includeReplies) {
        return true;
      }

      // TODO
      return t['in_reply_to_status_id'] == null || t['in_reply_to_user_id'] == null;
    }

    var filteredTweets = allTweets.where(includeTweet);

    var globalTweets = <String, Map<String, dynamic>>{};
    for (var e in filteredTweets) {
      var elm = e['content']['itemContent']['tweet_results']['result'];
      if (elm?['rest_id'] == null) {
        elm = elm?['tweet'];
      }
      if (elm?['rest_id'] != null) {
        globalTweets[elm['rest_id'] as String] = elm;
      }
    }
    //print('*** _createTweetsGraphql allTweets.length=${allTweets.length}, filteredTweets.length=${filteredTweets.length}, globalTweets.length=${globalTweets.length}');

    // One tweet that can't be parsed must not take down the whole page
    var tweets = <TweetWithCard>[];
    for (var e in globalTweets.values) {
      try {
        tweets.add(TweetWithCard.fromGraphqlJson(e, leanerFeeds: leanerFeeds));
      }
      catch (exc) {
        _SquawkerTwitterClient.log.warning('Skipping tweet ${e['rest_id']} that could not be parsed: $exc');
      }
    }

    return {for (var e in tweets) e.idStr!: e};
  }

  static Map<String, TweetWithCard> _createTweets(
      String entryPrefix, Map<String, dynamic> result, bool includeReplies) {
    var globalTweets = result['globalObjects']['tweets'] as Map<String, dynamic>;
    var globalUsers = result['globalObjects']['users'];

    bool includeTweet(dynamic t) {
      if (includeReplies) {
        return true;
      }

      return t['in_reply_to_status_id'] == null || t['in_reply_to_user_id'] == null;
    }

    var tweets = globalTweets.values
        .where(includeTweet)
        .map((e) => TweetWithCard.fromCardJson(globalTweets, globalUsers, e))
        .toList();

    return {for (var e in tweets) e.idStr!: e};
  }

  static Future<Map<String, dynamic>> getBroadcastDetails(String key) async {
    var response = await _twitterApi.client.get(Uri.https('api.x.com', '/1.1/live_video_stream/status/$key'));

    return json.decode(response.body);
  }
}

class TweetWithCard extends Tweet {
  String? noteText;
  Map<String, dynamic>? card;
  String? conversationIdStr;
  TweetWithCard? quotedStatusWithCard;
  TweetWithCard? retweetedStatusWithCard;
  bool? isTombstone;
  TweetWithCard? birdwatchQuotedStatus;

  TweetWithCard();

  @override
  Map<String, dynamic> toJson() {
    var json = super.toJson();
    json['card'] = card;
    json['conversationIdStr'] = conversationIdStr;
    json['quotedStatusWithCard'] = quotedStatusWithCard?.toJson();
    json['retweetedStatusWithCard'] = retweetedStatusWithCard?.toJson();
    json['isTombstone'] = isTombstone;

    return json;
  }

  factory TweetWithCard.tombstone(dynamic e) {
    var tweetWithCard = TweetWithCard();
    tweetWithCard.idStr = '';
    tweetWithCard.isTombstone = true;
    tweetWithCard.text = ((e['richText']?['text'] ?? e['text']?['text'] ?? L10n.current.this_tweet_is_unavailable) as String)
        .replaceFirst(' Learn more', '');

    return tweetWithCard;
  }

  factory TweetWithCard.fromJson(Map<String, dynamic> e) {
    var tweet = Tweet.fromJson(e);

    var tweetWithCard = TweetWithCard();
    tweetWithCard.card = e['card'];
    tweetWithCard.conversationIdStr = e['conversationIdStr'];
    tweetWithCard.createdAt = tweet.createdAt;
    tweetWithCard.entities = tweet.entities;
    tweetWithCard.displayTextRange = tweet.displayTextRange;
    tweetWithCard.extendedEntities = tweet.extendedEntities;
    tweetWithCard.favorited = tweet.favorited;
    tweetWithCard.favoriteCount = tweet.favoriteCount;
    tweetWithCard.fullText = tweet.fullText;
    tweetWithCard.idStr = tweet.idStr;
    tweetWithCard.inReplyToScreenName = tweet.inReplyToScreenName;
    tweetWithCard.inReplyToStatusIdStr = tweet.inReplyToStatusIdStr;
    tweetWithCard.inReplyToUserIdStr = tweet.inReplyToUserIdStr;
    tweetWithCard.isQuoteStatus = tweet.isQuoteStatus;
    tweetWithCard.isTombstone = e['is_tombstone'];
    tweetWithCard.lang = tweet.lang;
    tweetWithCard.quoteCount = tweet.quoteCount;
    tweetWithCard.quotedStatusIdStr = tweet.quotedStatusIdStr;
    tweetWithCard.quotedStatusPermalink = tweet.quotedStatusPermalink;
    tweetWithCard.quotedStatusWithCard = e['quotedStatusWithCard'] == null ? null : TweetWithCard.fromJson(e['quotedStatusWithCard']);
    tweetWithCard.replyCount = tweet.replyCount;
    tweetWithCard.retweetCount = tweet.retweetCount;
    tweetWithCard.retweeted = tweet.retweeted;
    tweetWithCard.retweetedStatus = tweet.retweetedStatus;
    tweetWithCard.retweetedStatusWithCard = e['retweetedStatusWithCard'] == null ? null : TweetWithCard.fromJson(e['retweetedStatusWithCard']);
    tweetWithCard.source = tweet.source;
    tweetWithCard.text = tweet.text;
    tweetWithCard.user = tweet.user;
    tweetWithCard.coordinates = tweet.coordinates;
    tweetWithCard.truncated = tweet.truncated;
    tweetWithCard.place = tweet.place;
    tweetWithCard.possiblySensitive = tweet.possiblySensitive;
    tweetWithCard.possiblySensitiveAppealable = tweet.possiblySensitiveAppealable;

    return tweetWithCard;
  }

  // A deleted or withheld tweet comes back as a TweetTombstone/TweetUnavailable without 'rest_id' nor 'tweet'
  static Map<String, dynamic>? _unwrapGraphqlTweet(dynamic statusResult) {
    var res = statusResult is Map ? statusResult['result'] : null;
    if (res is! Map<String, dynamic>) {
      return null;
    }
    if (res['rest_id'] != null) {
      return res;
    }
    var tweet = res['tweet'];
    return tweet is Map<String, dynamic> ? tweet : null;
  }

  factory TweetWithCard.fromGraphqlJson(Map<String, dynamic> result, {bool leanerFeeds = false}) {
    //print('*** TweetWithCard.fromGraphqlJson result.keys=[${result.keys.join(',')}]'); // TODO remove
    //if (result['legacy'] != null) print('*** TweetWithCard.fromGraphqlJson result[legacy].keys=[${result['legacy'].keys.join(',')}]'); // TODO remove
    var resultRetweetedStatusResult = result['retweeted_status_result'] ?? (result['legacy']?['retweeted_status_result'] ?? result['legacy']?['repostedStatusResults']);
    var retweetedTweet = _unwrapGraphqlTweet(resultRetweetedStatusResult);
    var retweetedStatus = retweetedTweet == null
        ? null
        : TweetWithCard.fromGraphqlJson(retweetedTweet);
    var resultQuotedStatusResult = result['quoted_status_result'] ?? (result['quoted_status_result']?['result']?['tombstone'] ?? result['quotedPostResults']);
    //if (resultQuotedStatusResult?['result'] != null) print('*** TweetWithCard.fromGraphqlJson resultQuotedStatusResult[result].keys=[${resultQuotedStatusResult['result'].keys.join(',')}]'); // TODO remove
    var quotedTweet = _unwrapGraphqlTweet(resultQuotedStatusResult);
    var quotedStatus = quotedTweet == null
        ? null
        : TweetWithCard.fromGraphqlJson(quotedTweet);
    var resCore = result['core']?['user_results']?['result'];
    resCore ??= result['core']?['user_result']?['result'];
    //if (resCore != null) print('*** TweetWithCard.fromGraphqlJson resCore.keys=[${resCore.keys.join(',')}]'); // TODO remove
    //if (resCore?['legacy'] != null) print('*** TweetWithCard.fromGraphqlJson resCore[legacy].keys=[${resCore['legacy'].keys?.join(',')}]'); // TODO remove
    //if (resCore?['core'] != null) print('*** TweetWithCard.fromGraphqlJson resCore[core].keys=[${resCore['core'].keys?.join(',')}]'); // TODO remove
    // Note 1: user.s name screen_name and created_at may be located in resCore['core']
    // Note 2: user.s image url may be located in resCore['avatar']['image_url']
    var user = UserWithExtra.fromJson({...(resCore['legacy'] ?? {}), ...(resCore['core'] ?? {}), 'id_str': resCore['rest_id'] ?? resCore['id'], 'ext_is_blue_verified': resCore['is_blue_verified'], 'avatar_image_url': resCore['avatar']?['image_url']});

    String? noteText;
    Entities? noteEntities;

    var noteResult = result['note_tweet']?['note_tweet_results']?['result'];
    if (noteResult?.isNotEmpty ?? false) {
      noteText = noteResult['text'];
      noteEntities = Entities.fromJson(noteResult['entity_set']);
    }

    TweetWithCard tweet = TweetWithCard.fromData(result['legacy'], noteText, noteEntities, user, retweetedStatus, quotedStatus);
    tweet.idStr ??= result['rest_id'];
    if (!leanerFeeds && tweet.card == null && result['card']?['legacy'] != null) {
      tweet.card = result['card']['legacy'];
      List bindingValuesList = tweet.card!['binding_values'] as List;
      Map<String, dynamic> bindingValues = bindingValuesList.fold({}, (prev, elm) { prev[elm['key']] = elm['value']; return prev; });
      tweet.card!['binding_values'] = bindingValues;
    }
    if (!leanerFeeds && result['birdwatch_pivot']?['subtitle'] != null) {
      var birdwatchSubtitle = TweetWithCard.rearrangeBirdwatch(result['birdwatch_pivot']['subtitle']);
      tweet.birdwatchQuotedStatus = TweetWithCard.fromJson(birdwatchSubtitle);
    }
    return tweet;
  }

  static Map<String, dynamic> rearrangeBirdwatch(Map<String, dynamic> birdwatch) {
    Map<String, dynamic> newBirdwatch = {};
    String text = birdwatch['text'];
    newBirdwatch['text'] = text;
    newBirdwatch['display_text_range'] = [0, text.length - 1];
    Map<String, dynamic> entities = birdwatch['entities'][0];
    int fromIndex = entities['fromIndex'];
    int toIndex = entities['toIndex'];
    String displayedUrl = text.substring(fromIndex, toIndex);
    String url = entities['ref']['url'];
    newBirdwatch['entities'] = {
      'urls': [
        {
          'display_url': displayedUrl,
          'expanded_url': url,
          'url': url,
          'indices': [fromIndex, toIndex]
        }
      ]
    };
    return newBirdwatch;
  }

  factory TweetWithCard.fromCardJson(Map<String, dynamic> tweets, Map<String, dynamic> users, Map<String, dynamic> e) {
    var user = e['user_id_str'] == null ? null : UserWithExtra.fromJson(users[e['user_id_str']]);

    var retweetedStatus = e['retweeted_status_id_str'] == null
        ? null
        : TweetWithCard.fromCardJson(tweets, users, tweets[e['retweeted_status_id_str']]);

    // Some quotes aren't returned, even though we're given their ID, so double check and don't fail with a null value
    TweetWithCard? quotedStatus;
    var quoteId = e['quoted_status_id_str'];
    if (quoteId != null && tweets[quoteId] != null) {
      quotedStatus = TweetWithCard.fromCardJson(tweets, users, tweets[quoteId]);
    }

    return TweetWithCard.fromData(e, null, null, user, retweetedStatus, quotedStatus);
  }

  factory TweetWithCard.fromData(Map<String, dynamic> e, String? noteText, Entities? noteEntities, UserWithExtra? user,
      TweetWithCard? retweetedStatus, TweetWithCard? quotedStatus) {
    //print('*** TweetWithCard.keys=[${e.keys.join(',')}]'); // TODO remove
    TweetWithCard tweet = TweetWithCard();
    tweet.card = e['card'];
    tweet.conversationIdStr = e['conversation_id_str'];
    tweet.createdAt = e['created_at'] != null ? convertTwitterDateTime(e['created_at'] as String?) : (e['created_at_ms'] != null ? convertTwitterDateTimeFromMs(e['created_at_ms'] as int?) : null);
    tweet.entities = e['entities'] != null ? Entities.fromJson(e['entities']) : null;
    tweet.extendedEntities = e['extended_entities'] == null ? null : Entities.fromJson(e['extended_entities']);
    tweet.favorited = e['favorited'] as bool?;
    tweet.favoriteCount = e['favorite_count'] as int?;
    tweet.fullText = e['full_text'] as String?;
    tweet.idStr = e['id_str'] as String?;
    tweet.inReplyToScreenName = e['in_reply_to_screen_name'] as String?;
    tweet.inReplyToStatusIdStr = e['in_reply_to_status_id_str'] as String?;
    tweet.inReplyToUserIdStr = e['in_reply_to_user_id_str'] as String?;
    tweet.isQuoteStatus = e['is_quote_status'] as bool?;
    tweet.isTombstone = e['is_tombstone'] as bool?;
    tweet.lang = e['lang'] as String?;
    tweet.possiblySensitive = e['possibly_sensitive'] as bool?;
    tweet.quoteCount = e['quote_count'] as int?;
    tweet.quotedStatusIdStr = e['quoted_status_id_str'] as String?;
    tweet.quotedStatusPermalink =
      e['quoted_status_permalink'] == null ? null : QuotedStatusPermalink.fromJson(e['quoted_status_permalink']);
    tweet.replyCount = e['reply_count'] as int?;
    tweet.retweetCount = e['retweet_count'] as int?;
    tweet.retweeted = e['retweeted'] as bool?;
    tweet.source = e['source'] as String?;
    tweet.text = e['text'] ?? e['full_text'] as String?;
    tweet.user = user;

    if (tweet.user != null) {
      tweet.user!.idStr = e['user_id_str'];
    }

    tweet.retweetedStatus = retweetedStatus;
    tweet.retweetedStatusWithCard = retweetedStatus;
    tweet.quotedStatus = quotedStatus;
    tweet.quotedStatusWithCard = quotedStatus;

    tweet.displayTextRange = (e['display_text_range'] as List<dynamic>?)?.map((e) => e as int).toList();

    // TODO
    tweet.coordinates = null;
    tweet.truncated = null;
    tweet.place = null;
    tweet.possiblySensitiveAppealable = null;

    tweet.noteText = noteText;
    if (noteEntities != null) {
      tweet.entities = tweet.entities == null ? noteEntities : copyEntities(noteEntities, tweet.entities!);
      tweet.extendedEntities =
        tweet.extendedEntities == null ? noteEntities : copyEntities(noteEntities, tweet.extendedEntities!);
    }

    return tweet;
  }

  static Entities copyEntities(Entities src, Entities trg) {
    if (src.media != null) {
      trg.media = src.media;
    }
    if (src.urls != null) {
      trg.urls = src.urls;
    }
    if (src.userMentions != null) {
      trg.userMentions = src.userMentions;
    }
    if (src.hashtags != null) {
      trg.hashtags = src.hashtags;
    }
    if (src.symbols != null) {
      trg.symbols = src.symbols;
    }
    if (src.polls != null) {
      trg.polls = src.polls;
    }
    return trg;
  }
}

class TweetChain {
  final String id;
  final List<TweetWithCard> tweets;
  final bool isPinned;

  TweetChain({required this.id, required this.tweets, required this.isPinned});

  factory TweetChain.fromJson(Map<String, dynamic> e) {
    var tweets = List.from(e['tweets']).map((e) => TweetWithCard.fromJson(e)).toList();

    return TweetChain(id: e['id'], tweets: tweets, isPinned: e['isPinned']);
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'tweets': tweets.map((e) => e.toJson()).toList(), 'isPinned': isPinned};
  }
}

class PaginatedUsers {
  List<UserWithExtra>? users;
  String? cursor;

  PaginatedUsers({this.users, this.cursor});
}

class Follows {
  final String? cursorBottom;
  final String? cursorTop;
  final List<UserWithExtra> users;

  Follows({required this.cursorBottom, required this.cursorTop, required this.users});
}

class TweetStatus {
  // final TweetChain after;
  // final TweetChain before;
  final String? cursorBottom;
  final String? cursorTop;
  final List<TweetChain> chains;

  TweetStatus({required this.chains, required this.cursorBottom, required this.cursorTop});
}

class SearchStatus<T> {
  final List<T> items;
  final String? cursorBottom;

  SearchStatus({required this.items, this.cursorBottom});
}

class TwitterError {
  final String uri;
  final int code;
  final String message;

  TwitterError({required this.uri, required this.code, required this.message});

  @override
  String toString() {
    return 'TwitterError{code: $code, message: $message, url: $uri}';
  }
}

class SearchHasNoTimelineException {
  final String? query;

  SearchHasNoTimelineException(this.query);

  @override
  String toString() {
    return 'The search has no timeline {query: $query}';
  }
}

class UnknownTimelineItemType implements Exception {
  final String type;
  final String entryId;

  UnknownTimelineItemType(this.type, this.entryId);

  @override
  String toString() {
    return 'Unknown timeline item type: {type: $type, entryId: $entryId}';
  }
}
