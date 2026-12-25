import 'dart:async';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/app_local_keys.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/utils/smart_search_helper.dart';
import 'package:team_ar/core/widgets/custom_text_form_field.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/chat/services/chat_presence_service.dart';
import 'package:team_ar/features/chat/services/supabase_chat_service.dart';
import '../logic/chat_cubit.dart';
import '../widget/chats_list_item.dart';

class AllChatsScreen extends StatefulWidget {
  const AllChatsScreen({super.key});

  @override
  State<AllChatsScreen> createState() => _AllChatsScreenState();
}

class _AllChatsScreenState extends State<AllChatsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final SupabaseChatService _supabaseChat = SupabaseChatService();
  String searchQuery = '';
  Set<String> _onlineUserIds = ChatPresenceService.instance.currentOnlineUserIds;
  StreamSubscription<Set<String>>? _presenceSub;
  StreamSubscription<void>? _chatsSignalSub;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _presenceSub =
        ChatPresenceService.instance.onlineUsersStream.listen((online) {
      if (mounted) setState(() => _onlineUserIds = online);
    });
    Future.microtask(() async {
      await ChatPresenceService.instance.onAppResumed();
      if (!mounted) return;
      context.read<ChatCubit>().getAllChats();
      final userId =
          await SharedPreferencesHelper.getString(AppConstants.userId) ?? '';
      if (!mounted || userId.isEmpty) return;
      _chatsSignalSub =
          _supabaseChat.watchUserChatsSignal(userId).listen((_) {
        _debounceTimer?.cancel();
        _debounceTimer = Timer(const Duration(milliseconds: 800), () {
          if (mounted) {
            context.read<ChatCubit>().refreshChatsSilently();
          }
        });
      });
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _presenceSub?.cancel();
    _chatsSignalSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.locale;
    return Scaffold(
      backgroundColor: Colors.white,
      body: BlocConsumer<ChatCubit, ChatState>(
        listener: (context, state) {
          if (state is GetChatsSuccess && state.isFromCache) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  safeTr(
                    'chat.cachedChatsBanner',
                    fallback:
                        'أنت تعرض بيانات محفوظة محلياً. قم بالاتصال بالإنترنت للحصول على أحدث المحادثات.',
                    context: context,
                  ),
                ),
                duration: const Duration(seconds: 3),
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is GetChatsLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is GetChatsFailure) {
            return Center(child: Text(state.message));
          }

          final List<ChatUserModel> allChats =
              state is GetChatsSuccess ? state.chats : [];

          final String rawQuery = _searchController.text;
          final List<ChatUserModel> filteredChats =
              SmartSearchHelper.normalize(rawQuery).isEmpty
                  ? List<ChatUserModel>.from(allChats)
                  : allChats.where((chat) {
                      final fullName = [
                        chat.firstName ?? '',
                        chat.lastName ?? '',
                      ].where((s) => s.trim().isNotEmpty).join(' ');
                      return SmartSearchHelper.matchesAnyField(rawQuery, [
                        chat.userName,
                        fullName,
                        chat.firstName,
                        chat.lastName,
                        chat.phoneNumber,
                        chat.whatsappNumber,
                        chat.email,
                      ]);
                    }).toList();

          // Sort by lastMessageDateTime descending (latest on top)
          filteredChats.sort((a, b) {
            final aTime = _parseDateTime(a.lastMessageDateTime);
            final bTime = _parseDateTime(b.lastMessageDateTime);
            return bTime.compareTo(aTime);
          });

          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 12.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.forum_rounded,
                            color: AppColors.newSecondaryColor,
                            size: 26.sp,
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            AppLocalKeys.chats.tr(),
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 22.sp,
                                  color: AppColors.newSecondaryColor,
                                ),
                          ),
                        ],
                      ),
                      if (allChats.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: AppColors.newSecondaryColor
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            allChats.length == 1
                                ? safeTr(
                                    'chat.conversationSingle',
                                    fallback: '1 محادثة',
                                    context: context,
                                  )
                                : safeTr(
                                    'chat.conversationsCount',
                                    fallback: '${allChats.length} محادثات',
                                    args: ['${allChats.length}'],
                                    context: context,
                                  ),
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                              color: AppColors.newSecondaryColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: 14.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Container(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hintText: AppLocalKeys.searchByName.tr(),
                      prefixIcon: Icons.search_rounded,
                      suffixIcon: _searchController.text.isNotEmpty
                          ? Icons.clear_rounded
                          : null,
                      onSuffixTap: _searchController.text.isNotEmpty
                          ? () {
                              setState(() {
                                _searchController.clear();
                                searchQuery = '';
                              });
                            }
                          : null,
                      isAdmin: true,
                      iconColor: AppColors.newSecondaryColor,
                      onChanged: (value) {
                        setState(() {
                          searchQuery = value;
                        });
                      },
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      context.read<ChatCubit>().getAllChats();
                    },
                    child: filteredChats.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: 80.h),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(20.r),
                                      decoration: BoxDecoration(
                                        color: AppColors.newSecondaryColor
                                            .withValues(alpha: 0.06),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 60.sp,
                                        color: AppColors.grey,
                                      ),
                                    ),
                                    SizedBox(height: 16.h),
                                    Text(
                                      _searchController.text.trim().isNotEmpty
                                          ? safeTr(
                                              'chat.noSearchMatches',
                                              fallback:
                                                  'لا توجد نتائج بحث مطابقة',
                                              context: context,
                                            )
                                          : safeTr(
                                              'chat.noConversations',
                                              fallback: 'لا توجد محادثات حالياً',
                                              context: context,
                                            ),
                                      style: TextStyle(
                                        color: AppColors.black
                                            .withValues(alpha: 0.7),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16.sp,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: EdgeInsets.only(bottom: 20.h, top: 4.h),
                            itemCount: filteredChats.length,
                            itemBuilder: (context, index) {
                              final clickedUser = filteredChats[index];
                              final peerId = clickedUser.id ?? '';
                              return ChatsListItem(
                                user: clickedUser,
                                isOnline: peerId.isNotEmpty &&
                                    _onlineUserIds.contains(peerId),
                                onTap: () async {
                                  final chatCubit = context.read<ChatCubit>();
                                  final parsedLastTime = _parseDateTime(
                                    clickedUser.lastMessageDateTime,
                                  );
                                  final lastMsgAt =
                                      parsedLastTime.millisecondsSinceEpoch > 0
                                          ? parsedLastTime
                                          : null;
                                  if (peerId.isNotEmpty) {
                                    unawaited(
                                      chatCubit.markChatReadImmediately(
                                        peerId,
                                        latestMessageTime: lastMsgAt,
                                      ),
                                    );
                                  }
                                  await Navigator.pushNamed(
                                    context,
                                    Routes.chat,
                                    arguments: clickedUser,
                                  );
                                  if (mounted) {
                                    _searchController.clear();
                                    setState(() {
                                      searchQuery = '';
                                    });
                                    if (peerId.isNotEmpty) {
                                      await chatCubit.markChatReadImmediately(
                                        peerId,
                                        latestMessageTime: lastMsgAt,
                                      );
                                    }
                                    await chatCubit.refreshChatsSilently();
                                  }
                                },
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  DateTime _parseDateTime(String? dateTimeString) {
    if (dateTimeString == null || dateTimeString.trim().isEmpty) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
    try {
      return DateTime.parse(dateTimeString);
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0); // fallback if invalid
    }
  }
}
