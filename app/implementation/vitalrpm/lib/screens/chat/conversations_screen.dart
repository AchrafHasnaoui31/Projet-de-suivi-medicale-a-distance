import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../services/messaging_service.dart';
import '../../environment.dart';
import '../../providers/user_provider.dart';
import '../../const/color_const.dart';
import '../../const/app_styles.dart';
import '../../utils/app_navigation.dart';
import '../../widgets/bottom_navbar_widget.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({Key? key}) : super(key: key);

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  late String currentUserId;
  late UserProvider userProvider;

  @override
  void initState() {
    super.initState();
    currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    userProvider = context.read<UserProvider>();
  }

  Future<Map<String, dynamic>> _getUserInfo(String userId) async {
    if (userId == Environment.aiReceiverId) {
      return {
        'name': 'AI Assistant',
        'email': 'ai@smarthealth',
        'userType': 'assistant',
      };
    }

    try {
      final query = await FirebaseFirestore.instance
          .collection('usermaster')
          .where('userId', isEqualTo: userId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        return {
          'name':
              '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim(),
          'email': data['emailAddress'] ?? data['email'] ?? '',
          'userType': data['usertype'] ?? data['userType'] ?? '',
        };
      }
      return {
        'name': 'Unknown User',
        'email': 'No email',
        'userType': 'unknown',
      };
    } catch (e) {
      return {
        'name': 'Error loading user',
        'email': 'No email',
        'userType': 'unknown',
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 2),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: Text(
          'Messages',
          style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
          onPressed: () => AppNavigation.popOrHome(context),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: MessagingService.getUserConversations(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error loading conversations',
                style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
              ),
            );
          }

          final conversations = snapshot.data ?? [];
          final aiConversation = conversations.where(
            (conversation) => conversation['userId'] == Environment.aiReceiverId,
          );
          final otherConversations = conversations.where(
            (conversation) => conversation['userId'] != Environment.aiReceiverId,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildAiQuickTile(
                existingConversation: aiConversation.isNotEmpty
                    ? aiConversation.first
                    : null,
              ),
              const SizedBox(height: 12),
              ...otherConversations.map((conversation) {
                return FutureBuilder<Map<String, dynamic>>(
                  future: _getUserInfo(conversation['userId']),
                  builder: (context, userSnapshot) {
                    final userInfo = userSnapshot.data ?? {
                      'name': 'Loading...',
                      'email': '',
                      'userType': 'unknown',
                    };

                    return _buildConversationTile(
                      conversation: conversation,
                      userInfo: userInfo,
                    );
                  },
                );
              }),
              if (otherConversations.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 28),
                  child: Column(
                    children: [
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 48,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No user conversations yet',
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
      ),
    );
  }

  Widget _buildConversationTile({
    required Map<String, dynamic> conversation,
    required Map<String, dynamic> userInfo,
  }) {
    final isUnread = !(conversation['isRead'] ?? false);
    final lastMessageTime = conversation['lastMessageTime'] as Timestamp?;
    final formattedTime = lastMessageTime != null 
        ? _formatTimestamp(lastMessageTime)
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppStyles.cardDecoration(
        boxShadow: AppStyles.cardShadow,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: AppColors.primaryGradient,
            ),
            borderRadius: BorderRadius.circular(25),
          ),
          child: Center(
            child: Text(
              _initialForName(userInfo['name'] as String?),
              style: AppStyles.heading3.copyWith(
                color: AppColors.textWhite,
              ),
            ),
          ),
        ),
        title: Text(
          userInfo['name'],
          style: AppStyles.bodyLarge.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              conversation['lastMessage'] ?? 'No message',
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              userInfo['userType'],
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formattedTime,
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (isUnread)
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
          ],
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatScreen(
                receiverId: conversation['userId'],
                receiverName: userInfo['name'],
              ),
            ),
          );
        },
      ),
    );
  }

  String _initialForName(String? name) {
    final t = name?.trim() ?? '';
    if (t.isEmpty) return '?';
    return t[0].toUpperCase();
  }

  Widget _buildAiQuickTile({Map<String, dynamic>? existingConversation}) {
    return Container(
      decoration: AppStyles.cardDecoration(
        boxShadow: AppStyles.cardShadow,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: AppColors.primaryGradient,
            ),
            borderRadius: BorderRadius.circular(25),
          ),
          child: Icon(Icons.smart_toy, color: AppColors.textWhite),
        ),
        title: Text(
          'AI Assistant',
          style: AppStyles.bodyLarge.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          existingConversation?['lastMessage'] ??
              'Ask health questions and get quick guidance',
          style: AppStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          Environment.isAiEnabled ? 'Online' : 'Configure key',
          style: AppStyles.bodySmall.copyWith(
            color: Environment.isAiEnabled
                ? AppColors.success
                : AppColors.warning,
          ),
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const ChatScreen(
                receiverId: Environment.aiReceiverId,
                receiverName: 'AI Assistant',
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatTimestamp(Timestamp timestamp) {
    final dateTime = timestamp.toDate();
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d';
    } else {
      return '${dateTime.day}/${dateTime.month}';
    }
  }
}
