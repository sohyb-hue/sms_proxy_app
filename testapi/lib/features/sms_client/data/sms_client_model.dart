class SmsClientMessage {
  final String id;
  final String senderUid;
  final String to;
  final String body;
  final String status;
  final String? error;
  final int createdAt;
  final int updatedAt;

  SmsClientMessage({
    required this.id,
    required this.senderUid,
    required this.to,
    required this.body,
    required this.status,
    this.error,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SmsClientMessage.fromMap(String id, Map<dynamic, dynamic> map) {
    return SmsClientMessage(
      id: id,
      senderUid: map['senderUid']?.toString() ?? '',
      to: map['to']?.toString() ?? '',
      body: map['body']?.toString() ?? '',
      status: map['status']?.toString() ?? 'queued',
      error: map['error']?.toString(),
      createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
