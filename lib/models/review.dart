/// Review model for Cloud District vape shop.
library;

class Review {
  const Review({
    required this.id,
    required this.productId,
    required this.userId,
    required this.userDisplayName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.userPhotoUrl,
    this.verifiedPurchase = false,
  });

  final String id;
  final String productId;
  final String userId;
  final String userDisplayName;
  final double rating; // 1.0–5.0
  final String comment;
  final DateTime createdAt;
  final String? userPhotoUrl;
  final bool verifiedPurchase;

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'userId': userId,
        'userDisplayName': userDisplayName,
        'rating': rating,
        'comment': comment,
        'createdAt': createdAt.toIso8601String(),
        'userPhotoUrl': userPhotoUrl,
        'verifiedPurchase': verifiedPurchase,
      };

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: json['id'] as String? ?? '',
        productId: json['productId'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        userDisplayName: json['userDisplayName'] as String? ?? 'Anonymous',
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        comment: json['comment'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        userPhotoUrl: json['userPhotoUrl'] as String?,
        verifiedPurchase: json['verifiedPurchase'] as bool? ?? false,
      );
}