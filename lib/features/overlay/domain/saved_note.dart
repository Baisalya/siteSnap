class SavedNote {
  final String id;
  final String text;
  final int lastUsedAt;
  final bool isFavorite;

  SavedNote({
    required this.id,
    required this.text,
    required this.lastUsedAt,
    this.isFavorite = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'lastUsedAt': lastUsedAt,
        'isFavorite': isFavorite,
      };

  factory SavedNote.fromJson(Map<String, dynamic> json) {
    return SavedNote(
      id: json['id'],
      text: json['text'],
      lastUsedAt: json['lastUsedAt'],
      isFavorite: json['isFavorite'] == true,
    );
  }

  SavedNote copyWith({String? text, int? lastUsedAt, bool? isFavorite}) {
    return SavedNote(
      id: id,
      text: text ?? this.text,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
