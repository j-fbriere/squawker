import 'package:material_ui/material_ui.dart';
import 'package:flutter_triple/flutter_triple.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:squawker/database/entities.dart';
import 'package:squawker/generated/l10n.dart';
import 'package:squawker/group/group_model.dart';

void showFeedSettings(BuildContext context, GroupModel model) {
  showModalBottomSheet(
      context: context,
      builder: (context) {
        var theme = Theme.of(context);

        return SizedBox(
          height: 250,
          child: Container(
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(25),
                topRight: Radius.circular(25),
              ),
            ),
            child: Column(
              children: [
                AppBar(
                  leading: IconButton(
                      icon: const Icon(Symbols.arrow_back_rounded),
                      onPressed: () {
                        Navigator.of(context).pop();
                      }),
                  title: Text(L10n.of(context).filters),
                ),
                Container(
                    alignment: Alignment.centerLeft,
                    margin: const EdgeInsets.only(bottom: 8, top: 16, left: 16, right: 16),
                    child: Text(
                      L10n.of(context).note_due_to_a_twitter_limitation_not_all_tweets_may_be_included,
                      style: TextStyle(
                        color: Theme.of(context).disabledColor,
                      ),
                    )),
                ScopedBuilder<GroupModel, SubscriptionGroupGet>(
                  store: model,
                  onState: (_, state) {
                    return Column(
                      children: [
                        SwitchListTile(
                            title: Text(
                              L10n.of(context).include_replies,
                            ),
                            value: model.state.includeReplies,
                            onChanged: (value) async {
                              await model.toggleSubscriptionGroupIncludeReplies(value);
                            }),
                        SwitchListTile(
                            title: Text(
                              L10n.of(context).include_retweets,
                            ),
                            value: model.state.includeRetweets,
                            onChanged: (value) async {
                              await model.toggleSubscriptionGroupIncludeRetweets(value);
                            }),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      });
}
