// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ProjectsTable extends Projects with TableInfo<$ProjectsTable, Project> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ProjectType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ProjectType>($ProjectsTable.$convertertype);
  @override
  late final GeneratedColumnWithTypeConverter<ProjectAccent, String> accent =
      GeneratedColumn<String>(
        'accent',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ProjectAccent>($ProjectsTable.$converteraccent);
  static const VerificationMeta _voiceIdMeta = const VerificationMeta(
    'voiceId',
  );
  @override
  late final GeneratedColumn<String> voiceId = GeneratedColumn<String>(
    'voice_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _settingsJsonMeta = const VerificationMeta(
    'settingsJson',
  );
  @override
  late final GeneratedColumn<String> settingsJson = GeneratedColumn<String>(
    'settings_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    type,
    accent,
    voiceId,
    settingsJson,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<Project> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('voice_id')) {
      context.handle(
        _voiceIdMeta,
        voiceId.isAcceptableOrUnknown(data['voice_id']!, _voiceIdMeta),
      );
    }
    if (data.containsKey('settings_json')) {
      context.handle(
        _settingsJsonMeta,
        settingsJson.isAcceptableOrUnknown(
          data['settings_json']!,
          _settingsJsonMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Project map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Project(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      type: $ProjectsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      accent: $ProjectsTable.$converteraccent.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}accent'],
        )!,
      ),
      voiceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}voice_id'],
      ),
      settingsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settings_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProjectsTable createAlias(String alias) {
    return $ProjectsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ProjectType, String, String> $convertertype =
      const EnumNameConverter<ProjectType>(ProjectType.values);
  static JsonTypeConverter2<ProjectAccent, String, String> $converteraccent =
      const EnumNameConverter<ProjectAccent>(ProjectAccent.values);
}

class ProjectsCompanion extends UpdateCompanion<Project> {
  final Value<int> id;
  final Value<String> title;
  final Value<ProjectType> type;
  final Value<ProjectAccent> accent;
  final Value<String?> voiceId;
  final Value<String> settingsJson;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  const ProjectsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.type = const Value.absent(),
    this.accent = const Value.absent(),
    this.voiceId = const Value.absent(),
    this.settingsJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  ProjectsCompanion.insert({
    this.id = const Value.absent(),
    required String title,
    required ProjectType type,
    required ProjectAccent accent,
    this.voiceId = const Value.absent(),
    this.settingsJson = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
  }) : title = Value(title),
       type = Value(type),
       accent = Value(accent),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Project> custom({
    Expression<int>? id,
    Expression<String>? title,
    Expression<String>? type,
    Expression<String>? accent,
    Expression<String>? voiceId,
    Expression<String>? settingsJson,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (type != null) 'type': type,
      if (accent != null) 'accent': accent,
      if (voiceId != null) 'voice_id': voiceId,
      if (settingsJson != null) 'settings_json': settingsJson,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  ProjectsCompanion copyWith({
    Value<int>? id,
    Value<String>? title,
    Value<ProjectType>? type,
    Value<ProjectAccent>? accent,
    Value<String?>? voiceId,
    Value<String>? settingsJson,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
  }) {
    return ProjectsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      accent: accent ?? this.accent,
      voiceId: voiceId ?? this.voiceId,
      settingsJson: settingsJson ?? this.settingsJson,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $ProjectsTable.$convertertype.toSql(type.value),
      );
    }
    if (accent.present) {
      map['accent'] = Variable<String>(
        $ProjectsTable.$converteraccent.toSql(accent.value),
      );
    }
    if (voiceId.present) {
      map['voice_id'] = Variable<String>(voiceId.value);
    }
    if (settingsJson.present) {
      map['settings_json'] = Variable<String>(settingsJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('type: $type, ')
          ..write('accent: $accent, ')
          ..write('voiceId: $voiceId, ')
          ..write('settingsJson: $settingsJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $CharactersTable extends Characters
    with TableInfo<$CharactersTable, Character> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CharactersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES projects (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _voiceIdMeta = const VerificationMeta(
    'voiceId',
  );
  @override
  late final GeneratedColumn<String> voiceId = GeneratedColumn<String>(
    'voice_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorIndexMeta = const VerificationMeta(
    'colorIndex',
  );
  @override
  late final GeneratedColumn<int> colorIndex = GeneratedColumn<int>(
    'color_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _speedOffsetMeta = const VerificationMeta(
    'speedOffset',
  );
  @override
  late final GeneratedColumn<int> speedOffset = GeneratedColumn<int>(
    'speed_offset',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    name,
    voiceId,
    order,
    colorIndex,
    speedOffset,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'characters';
  @override
  VerificationContext validateIntegrity(
    Insertable<Character> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('voice_id')) {
      context.handle(
        _voiceIdMeta,
        voiceId.isAcceptableOrUnknown(data['voice_id']!, _voiceIdMeta),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('color_index')) {
      context.handle(
        _colorIndexMeta,
        colorIndex.isAcceptableOrUnknown(data['color_index']!, _colorIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_colorIndexMeta);
    }
    if (data.containsKey('speed_offset')) {
      context.handle(
        _speedOffsetMeta,
        speedOffset.isAcceptableOrUnknown(
          data['speed_offset']!,
          _speedOffsetMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Character map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Character(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}project_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      voiceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}voice_id'],
      ),
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      colorIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_index'],
      )!,
      speedOffset: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}speed_offset'],
      )!,
    );
  }

  @override
  $CharactersTable createAlias(String alias) {
    return $CharactersTable(attachedDatabase, alias);
  }
}

class CharactersCompanion extends UpdateCompanion<Character> {
  final Value<int> id;
  final Value<int> projectId;
  final Value<String> name;
  final Value<String?> voiceId;
  final Value<int> order;
  final Value<int> colorIndex;
  final Value<int> speedOffset;
  const CharactersCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.name = const Value.absent(),
    this.voiceId = const Value.absent(),
    this.order = const Value.absent(),
    this.colorIndex = const Value.absent(),
    this.speedOffset = const Value.absent(),
  });
  CharactersCompanion.insert({
    this.id = const Value.absent(),
    required int projectId,
    required String name,
    this.voiceId = const Value.absent(),
    required int order,
    required int colorIndex,
    this.speedOffset = const Value.absent(),
  }) : projectId = Value(projectId),
       name = Value(name),
       order = Value(order),
       colorIndex = Value(colorIndex);
  static Insertable<Character> custom({
    Expression<int>? id,
    Expression<int>? projectId,
    Expression<String>? name,
    Expression<String>? voiceId,
    Expression<int>? order,
    Expression<int>? colorIndex,
    Expression<int>? speedOffset,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (name != null) 'name': name,
      if (voiceId != null) 'voice_id': voiceId,
      if (order != null) 'order': order,
      if (colorIndex != null) 'color_index': colorIndex,
      if (speedOffset != null) 'speed_offset': speedOffset,
    });
  }

  CharactersCompanion copyWith({
    Value<int>? id,
    Value<int>? projectId,
    Value<String>? name,
    Value<String?>? voiceId,
    Value<int>? order,
    Value<int>? colorIndex,
    Value<int>? speedOffset,
  }) {
    return CharactersCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      name: name ?? this.name,
      voiceId: voiceId ?? this.voiceId,
      order: order ?? this.order,
      colorIndex: colorIndex ?? this.colorIndex,
      speedOffset: speedOffset ?? this.speedOffset,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (voiceId.present) {
      map['voice_id'] = Variable<String>(voiceId.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (colorIndex.present) {
      map['color_index'] = Variable<int>(colorIndex.value);
    }
    if (speedOffset.present) {
      map['speed_offset'] = Variable<int>(speedOffset.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CharactersCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('name: $name, ')
          ..write('voiceId: $voiceId, ')
          ..write('order: $order, ')
          ..write('colorIndex: $colorIndex, ')
          ..write('speedOffset: $speedOffset')
          ..write(')'))
        .toString();
  }
}

class $SegmentsTable extends Segments with TableInfo<$SegmentsTable, Segment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SegmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES projects (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _characterIdMeta = const VerificationMeta(
    'characterId',
  );
  @override
  late final GeneratedColumn<int> characterId = GeneratedColumn<int>(
    'character_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES characters (id)',
    ),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paragraphIndexMeta = const VerificationMeta(
    'paragraphIndex',
  );
  @override
  late final GeneratedColumn<int> paragraphIndex = GeneratedColumn<int>(
    'paragraph_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _audioStaleMeta = const VerificationMeta(
    'audioStale',
  );
  @override
  late final GeneratedColumn<bool> audioStale = GeneratedColumn<bool>(
    'audio_stale',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("audio_stale" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _renderedSpeedMeta = const VerificationMeta(
    'renderedSpeed',
  );
  @override
  late final GeneratedColumn<int> renderedSpeed = GeneratedColumn<int>(
    'rendered_speed',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dictionaryStaleMeta = const VerificationMeta(
    'dictionaryStale',
  );
  @override
  late final GeneratedColumn<bool> dictionaryStale = GeneratedColumn<bool>(
    'dictionary_stale',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dictionary_stale" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    characterId,
    content,
    order,
    paragraphIndex,
    audioStale,
    renderedSpeed,
    dictionaryStale,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'segments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Segment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('character_id')) {
      context.handle(
        _characterIdMeta,
        characterId.isAcceptableOrUnknown(
          data['character_id']!,
          _characterIdMeta,
        ),
      );
    }
    if (data.containsKey('text')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['text']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    } else if (isInserting) {
      context.missing(_orderMeta);
    }
    if (data.containsKey('paragraph_index')) {
      context.handle(
        _paragraphIndexMeta,
        paragraphIndex.isAcceptableOrUnknown(
          data['paragraph_index']!,
          _paragraphIndexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_paragraphIndexMeta);
    }
    if (data.containsKey('audio_stale')) {
      context.handle(
        _audioStaleMeta,
        audioStale.isAcceptableOrUnknown(data['audio_stale']!, _audioStaleMeta),
      );
    }
    if (data.containsKey('rendered_speed')) {
      context.handle(
        _renderedSpeedMeta,
        renderedSpeed.isAcceptableOrUnknown(
          data['rendered_speed']!,
          _renderedSpeedMeta,
        ),
      );
    }
    if (data.containsKey('dictionary_stale')) {
      context.handle(
        _dictionaryStaleMeta,
        dictionaryStale.isAcceptableOrUnknown(
          data['dictionary_stale']!,
          _dictionaryStaleMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Segment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Segment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}project_id'],
      )!,
      characterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}character_id'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      paragraphIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paragraph_index'],
      )!,
      audioStale: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}audio_stale'],
      )!,
      renderedSpeed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rendered_speed'],
      ),
      dictionaryStale: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dictionary_stale'],
      )!,
    );
  }

  @override
  $SegmentsTable createAlias(String alias) {
    return $SegmentsTable(attachedDatabase, alias);
  }
}

class SegmentsCompanion extends UpdateCompanion<Segment> {
  final Value<int> id;
  final Value<int> projectId;
  final Value<int?> characterId;
  final Value<String> content;
  final Value<int> order;
  final Value<int> paragraphIndex;
  final Value<bool> audioStale;
  final Value<int?> renderedSpeed;
  final Value<bool> dictionaryStale;
  const SegmentsCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.characterId = const Value.absent(),
    this.content = const Value.absent(),
    this.order = const Value.absent(),
    this.paragraphIndex = const Value.absent(),
    this.audioStale = const Value.absent(),
    this.renderedSpeed = const Value.absent(),
    this.dictionaryStale = const Value.absent(),
  });
  SegmentsCompanion.insert({
    this.id = const Value.absent(),
    required int projectId,
    this.characterId = const Value.absent(),
    required String content,
    required int order,
    required int paragraphIndex,
    this.audioStale = const Value.absent(),
    this.renderedSpeed = const Value.absent(),
    this.dictionaryStale = const Value.absent(),
  }) : projectId = Value(projectId),
       content = Value(content),
       order = Value(order),
       paragraphIndex = Value(paragraphIndex);
  static Insertable<Segment> custom({
    Expression<int>? id,
    Expression<int>? projectId,
    Expression<int>? characterId,
    Expression<String>? content,
    Expression<int>? order,
    Expression<int>? paragraphIndex,
    Expression<bool>? audioStale,
    Expression<int>? renderedSpeed,
    Expression<bool>? dictionaryStale,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (characterId != null) 'character_id': characterId,
      if (content != null) 'text': content,
      if (order != null) 'order': order,
      if (paragraphIndex != null) 'paragraph_index': paragraphIndex,
      if (audioStale != null) 'audio_stale': audioStale,
      if (renderedSpeed != null) 'rendered_speed': renderedSpeed,
      if (dictionaryStale != null) 'dictionary_stale': dictionaryStale,
    });
  }

  SegmentsCompanion copyWith({
    Value<int>? id,
    Value<int>? projectId,
    Value<int?>? characterId,
    Value<String>? content,
    Value<int>? order,
    Value<int>? paragraphIndex,
    Value<bool>? audioStale,
    Value<int?>? renderedSpeed,
    Value<bool>? dictionaryStale,
  }) {
    return SegmentsCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      characterId: characterId ?? this.characterId,
      content: content ?? this.content,
      order: order ?? this.order,
      paragraphIndex: paragraphIndex ?? this.paragraphIndex,
      audioStale: audioStale ?? this.audioStale,
      renderedSpeed: renderedSpeed ?? this.renderedSpeed,
      dictionaryStale: dictionaryStale ?? this.dictionaryStale,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (characterId.present) {
      map['character_id'] = Variable<int>(characterId.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (paragraphIndex.present) {
      map['paragraph_index'] = Variable<int>(paragraphIndex.value);
    }
    if (audioStale.present) {
      map['audio_stale'] = Variable<bool>(audioStale.value);
    }
    if (renderedSpeed.present) {
      map['rendered_speed'] = Variable<int>(renderedSpeed.value);
    }
    if (dictionaryStale.present) {
      map['dictionary_stale'] = Variable<bool>(dictionaryStale.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SegmentsCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('characterId: $characterId, ')
          ..write('content: $content, ')
          ..write('order: $order, ')
          ..write('paragraphIndex: $paragraphIndex, ')
          ..write('audioStale: $audioStale, ')
          ..write('renderedSpeed: $renderedSpeed, ')
          ..write('dictionaryStale: $dictionaryStale')
          ..write(')'))
        .toString();
  }
}

class $AudioCacheTable extends AudioCache
    with TableInfo<$AudioCacheTable, AudioCacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AudioCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
    'hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelIdMeta = const VerificationMeta(
    'modelId',
  );
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
    'model_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<List<String>, String>
  unknownWords = GeneratedColumn<String>(
    'unknown_words',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  ).withConverter<List<String>>($AudioCacheTable.$converterunknownWords);
  @override
  List<GeneratedColumn> get $columns => [
    hash,
    filePath,
    durationMs,
    modelId,
    createdAt,
    unknownWords,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audio_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<AudioCacheEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('hash')) {
      context.handle(
        _hashMeta,
        hash.isAcceptableOrUnknown(data['hash']!, _hashMeta),
      );
    } else if (isInserting) {
      context.missing(_hashMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(
        _modelIdMeta,
        modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hash};
  @override
  AudioCacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AudioCacheEntry(
      hash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hash'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      modelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model_id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      unknownWords: $AudioCacheTable.$converterunknownWords.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}unknown_words'],
        )!,
      ),
    );
  }

  @override
  $AudioCacheTable createAlias(String alias) {
    return $AudioCacheTable(attachedDatabase, alias);
  }

  static TypeConverter<List<String>, String> $converterunknownWords =
      const StringListConverter();
}

class AudioCacheEntry extends DataClass implements Insertable<AudioCacheEntry> {
  final String hash;
  final String filePath;
  final int durationMs;
  final String modelId;
  final DateTime createdAt;

  /// Từ lạ trong câu, dạng mảng JSON, xem `PcmAudio.unknownWords`.
  final List<String> unknownWords;
  const AudioCacheEntry({
    required this.hash,
    required this.filePath,
    required this.durationMs,
    required this.modelId,
    required this.createdAt,
    required this.unknownWords,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['hash'] = Variable<String>(hash);
    map['file_path'] = Variable<String>(filePath);
    map['duration_ms'] = Variable<int>(durationMs);
    map['model_id'] = Variable<String>(modelId);
    map['created_at'] = Variable<DateTime>(createdAt);
    {
      map['unknown_words'] = Variable<String>(
        $AudioCacheTable.$converterunknownWords.toSql(unknownWords),
      );
    }
    return map;
  }

  AudioCacheCompanion toCompanion(bool nullToAbsent) {
    return AudioCacheCompanion(
      hash: Value(hash),
      filePath: Value(filePath),
      durationMs: Value(durationMs),
      modelId: Value(modelId),
      createdAt: Value(createdAt),
      unknownWords: Value(unknownWords),
    );
  }

  factory AudioCacheEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AudioCacheEntry(
      hash: serializer.fromJson<String>(json['hash']),
      filePath: serializer.fromJson<String>(json['filePath']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      modelId: serializer.fromJson<String>(json['modelId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      unknownWords: serializer.fromJson<List<String>>(json['unknownWords']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hash': serializer.toJson<String>(hash),
      'filePath': serializer.toJson<String>(filePath),
      'durationMs': serializer.toJson<int>(durationMs),
      'modelId': serializer.toJson<String>(modelId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'unknownWords': serializer.toJson<List<String>>(unknownWords),
    };
  }

  AudioCacheEntry copyWith({
    String? hash,
    String? filePath,
    int? durationMs,
    String? modelId,
    DateTime? createdAt,
    List<String>? unknownWords,
  }) => AudioCacheEntry(
    hash: hash ?? this.hash,
    filePath: filePath ?? this.filePath,
    durationMs: durationMs ?? this.durationMs,
    modelId: modelId ?? this.modelId,
    createdAt: createdAt ?? this.createdAt,
    unknownWords: unknownWords ?? this.unknownWords,
  );
  AudioCacheEntry copyWithCompanion(AudioCacheCompanion data) {
    return AudioCacheEntry(
      hash: data.hash.present ? data.hash.value : this.hash,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      unknownWords: data.unknownWords.present
          ? data.unknownWords.value
          : this.unknownWords,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AudioCacheEntry(')
          ..write('hash: $hash, ')
          ..write('filePath: $filePath, ')
          ..write('durationMs: $durationMs, ')
          ..write('modelId: $modelId, ')
          ..write('createdAt: $createdAt, ')
          ..write('unknownWords: $unknownWords')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(hash, filePath, durationMs, modelId, createdAt, unknownWords);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AudioCacheEntry &&
          other.hash == this.hash &&
          other.filePath == this.filePath &&
          other.durationMs == this.durationMs &&
          other.modelId == this.modelId &&
          other.createdAt == this.createdAt &&
          other.unknownWords == this.unknownWords);
}

class AudioCacheCompanion extends UpdateCompanion<AudioCacheEntry> {
  final Value<String> hash;
  final Value<String> filePath;
  final Value<int> durationMs;
  final Value<String> modelId;
  final Value<DateTime> createdAt;
  final Value<List<String>> unknownWords;
  final Value<int> rowid;
  const AudioCacheCompanion({
    this.hash = const Value.absent(),
    this.filePath = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.modelId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.unknownWords = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AudioCacheCompanion.insert({
    required String hash,
    required String filePath,
    required int durationMs,
    required String modelId,
    required DateTime createdAt,
    this.unknownWords = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : hash = Value(hash),
       filePath = Value(filePath),
       durationMs = Value(durationMs),
       modelId = Value(modelId),
       createdAt = Value(createdAt);
  static Insertable<AudioCacheEntry> custom({
    Expression<String>? hash,
    Expression<String>? filePath,
    Expression<int>? durationMs,
    Expression<String>? modelId,
    Expression<DateTime>? createdAt,
    Expression<String>? unknownWords,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hash != null) 'hash': hash,
      if (filePath != null) 'file_path': filePath,
      if (durationMs != null) 'duration_ms': durationMs,
      if (modelId != null) 'model_id': modelId,
      if (createdAt != null) 'created_at': createdAt,
      if (unknownWords != null) 'unknown_words': unknownWords,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AudioCacheCompanion copyWith({
    Value<String>? hash,
    Value<String>? filePath,
    Value<int>? durationMs,
    Value<String>? modelId,
    Value<DateTime>? createdAt,
    Value<List<String>>? unknownWords,
    Value<int>? rowid,
  }) {
    return AudioCacheCompanion(
      hash: hash ?? this.hash,
      filePath: filePath ?? this.filePath,
      durationMs: durationMs ?? this.durationMs,
      modelId: modelId ?? this.modelId,
      createdAt: createdAt ?? this.createdAt,
      unknownWords: unknownWords ?? this.unknownWords,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (unknownWords.present) {
      map['unknown_words'] = Variable<String>(
        $AudioCacheTable.$converterunknownWords.toSql(unknownWords.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AudioCacheCompanion(')
          ..write('hash: $hash, ')
          ..write('filePath: $filePath, ')
          ..write('durationMs: $durationMs, ')
          ..write('modelId: $modelId, ')
          ..write('createdAt: $createdAt, ')
          ..write('unknownWords: $unknownWords, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExportsTable extends Exports
    with TableInfo<$ExportsTable, ExportRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExportsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES projects (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<ExportFormat, String> format =
      GeneratedColumn<String>(
        'format',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ExportFormat>($ExportsTable.$converterformat);
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    projectId,
    format,
    filePath,
    size,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exports';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExportRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ExportRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExportRecord(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}project_id'],
      )!,
      format: $ExportsTable.$converterformat.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}format'],
        )!,
      ),
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ExportsTable createAlias(String alias) {
    return $ExportsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ExportFormat, String, String> $converterformat =
      const EnumNameConverter<ExportFormat>(ExportFormat.values);
}

class ExportRecord extends DataClass implements Insertable<ExportRecord> {
  final int id;
  final int projectId;
  final ExportFormat format;
  final String filePath;

  /// Số byte của tệp.
  final int size;
  final DateTime createdAt;
  const ExportRecord({
    required this.id,
    required this.projectId,
    required this.format,
    required this.filePath,
    required this.size,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['project_id'] = Variable<int>(projectId);
    {
      map['format'] = Variable<String>(
        $ExportsTable.$converterformat.toSql(format),
      );
    }
    map['file_path'] = Variable<String>(filePath);
    map['size'] = Variable<int>(size);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ExportsCompanion toCompanion(bool nullToAbsent) {
    return ExportsCompanion(
      id: Value(id),
      projectId: Value(projectId),
      format: Value(format),
      filePath: Value(filePath),
      size: Value(size),
      createdAt: Value(createdAt),
    );
  }

  factory ExportRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExportRecord(
      id: serializer.fromJson<int>(json['id']),
      projectId: serializer.fromJson<int>(json['projectId']),
      format: $ExportsTable.$converterformat.fromJson(
        serializer.fromJson<String>(json['format']),
      ),
      filePath: serializer.fromJson<String>(json['filePath']),
      size: serializer.fromJson<int>(json['size']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'projectId': serializer.toJson<int>(projectId),
      'format': serializer.toJson<String>(
        $ExportsTable.$converterformat.toJson(format),
      ),
      'filePath': serializer.toJson<String>(filePath),
      'size': serializer.toJson<int>(size),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ExportRecord copyWith({
    int? id,
    int? projectId,
    ExportFormat? format,
    String? filePath,
    int? size,
    DateTime? createdAt,
  }) => ExportRecord(
    id: id ?? this.id,
    projectId: projectId ?? this.projectId,
    format: format ?? this.format,
    filePath: filePath ?? this.filePath,
    size: size ?? this.size,
    createdAt: createdAt ?? this.createdAt,
  );
  ExportRecord copyWithCompanion(ExportsCompanion data) {
    return ExportRecord(
      id: data.id.present ? data.id.value : this.id,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      format: data.format.present ? data.format.value : this.format,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      size: data.size.present ? data.size.value : this.size,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExportRecord(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('format: $format, ')
          ..write('filePath: $filePath, ')
          ..write('size: $size, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, projectId, format, filePath, size, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExportRecord &&
          other.id == this.id &&
          other.projectId == this.projectId &&
          other.format == this.format &&
          other.filePath == this.filePath &&
          other.size == this.size &&
          other.createdAt == this.createdAt);
}

class ExportsCompanion extends UpdateCompanion<ExportRecord> {
  final Value<int> id;
  final Value<int> projectId;
  final Value<ExportFormat> format;
  final Value<String> filePath;
  final Value<int> size;
  final Value<DateTime> createdAt;
  const ExportsCompanion({
    this.id = const Value.absent(),
    this.projectId = const Value.absent(),
    this.format = const Value.absent(),
    this.filePath = const Value.absent(),
    this.size = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  ExportsCompanion.insert({
    this.id = const Value.absent(),
    required int projectId,
    required ExportFormat format,
    required String filePath,
    required int size,
    required DateTime createdAt,
  }) : projectId = Value(projectId),
       format = Value(format),
       filePath = Value(filePath),
       size = Value(size),
       createdAt = Value(createdAt);
  static Insertable<ExportRecord> custom({
    Expression<int>? id,
    Expression<int>? projectId,
    Expression<String>? format,
    Expression<String>? filePath,
    Expression<int>? size,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (projectId != null) 'project_id': projectId,
      if (format != null) 'format': format,
      if (filePath != null) 'file_path': filePath,
      if (size != null) 'size': size,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  ExportsCompanion copyWith({
    Value<int>? id,
    Value<int>? projectId,
    Value<ExportFormat>? format,
    Value<String>? filePath,
    Value<int>? size,
    Value<DateTime>? createdAt,
  }) {
    return ExportsCompanion(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      format: format ?? this.format,
      filePath: filePath ?? this.filePath,
      size: size ?? this.size,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(
        $ExportsTable.$converterformat.toSql(format.value),
      );
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExportsCompanion(')
          ..write('id: $id, ')
          ..write('projectId: $projectId, ')
          ..write('format: $format, ')
          ..write('filePath: $filePath, ')
          ..write('size: $size, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $PronunciationsTable extends Pronunciations
    with TableInfo<$PronunciationsTable, Pronunciation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PronunciationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wordMeta = const VerificationMeta('word');
  @override
  late final GeneratedColumn<String> word = GeneratedColumn<String>(
    'word',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _replacementMeta = const VerificationMeta(
    'replacement',
  );
  @override
  late final GeneratedColumn<String> replacement = GeneratedColumn<String>(
    'replacement',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _matchCaseMeta = const VerificationMeta(
    'matchCase',
  );
  @override
  late final GeneratedColumn<bool> matchCase = GeneratedColumn<bool>(
    'match_case',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("match_case" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [word, replacement, matchCase];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pronunciations';
  @override
  VerificationContext validateIntegrity(
    Insertable<Pronunciation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('word')) {
      context.handle(
        _wordMeta,
        word.isAcceptableOrUnknown(data['word']!, _wordMeta),
      );
    } else if (isInserting) {
      context.missing(_wordMeta);
    }
    if (data.containsKey('replacement')) {
      context.handle(
        _replacementMeta,
        replacement.isAcceptableOrUnknown(
          data['replacement']!,
          _replacementMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_replacementMeta);
    }
    if (data.containsKey('match_case')) {
      context.handle(
        _matchCaseMeta,
        matchCase.isAcceptableOrUnknown(data['match_case']!, _matchCaseMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {word};
  @override
  Pronunciation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Pronunciation(
      word: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word'],
      )!,
      replacement: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement'],
      )!,
      matchCase: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}match_case'],
      )!,
    );
  }

  @override
  $PronunciationsTable createAlias(String alias) {
    return $PronunciationsTable(attachedDatabase, alias);
  }
}

class Pronunciation extends DataClass implements Insertable<Pronunciation> {
  final String word;
  final String replacement;

  /// Chỉ khớp khi đúng cả chữ hoa, chữ thường.
  final bool matchCase;
  const Pronunciation({
    required this.word,
    required this.replacement,
    required this.matchCase,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['word'] = Variable<String>(word);
    map['replacement'] = Variable<String>(replacement);
    map['match_case'] = Variable<bool>(matchCase);
    return map;
  }

  PronunciationsCompanion toCompanion(bool nullToAbsent) {
    return PronunciationsCompanion(
      word: Value(word),
      replacement: Value(replacement),
      matchCase: Value(matchCase),
    );
  }

  factory Pronunciation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Pronunciation(
      word: serializer.fromJson<String>(json['word']),
      replacement: serializer.fromJson<String>(json['replacement']),
      matchCase: serializer.fromJson<bool>(json['matchCase']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'word': serializer.toJson<String>(word),
      'replacement': serializer.toJson<String>(replacement),
      'matchCase': serializer.toJson<bool>(matchCase),
    };
  }

  Pronunciation copyWith({
    String? word,
    String? replacement,
    bool? matchCase,
  }) => Pronunciation(
    word: word ?? this.word,
    replacement: replacement ?? this.replacement,
    matchCase: matchCase ?? this.matchCase,
  );
  Pronunciation copyWithCompanion(PronunciationsCompanion data) {
    return Pronunciation(
      word: data.word.present ? data.word.value : this.word,
      replacement: data.replacement.present
          ? data.replacement.value
          : this.replacement,
      matchCase: data.matchCase.present ? data.matchCase.value : this.matchCase,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Pronunciation(')
          ..write('word: $word, ')
          ..write('replacement: $replacement, ')
          ..write('matchCase: $matchCase')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(word, replacement, matchCase);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Pronunciation &&
          other.word == this.word &&
          other.replacement == this.replacement &&
          other.matchCase == this.matchCase);
}

class PronunciationsCompanion extends UpdateCompanion<Pronunciation> {
  final Value<String> word;
  final Value<String> replacement;
  final Value<bool> matchCase;
  final Value<int> rowid;
  const PronunciationsCompanion({
    this.word = const Value.absent(),
    this.replacement = const Value.absent(),
    this.matchCase = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PronunciationsCompanion.insert({
    required String word,
    required String replacement,
    this.matchCase = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : word = Value(word),
       replacement = Value(replacement);
  static Insertable<Pronunciation> custom({
    Expression<String>? word,
    Expression<String>? replacement,
    Expression<bool>? matchCase,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (word != null) 'word': word,
      if (replacement != null) 'replacement': replacement,
      if (matchCase != null) 'match_case': matchCase,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PronunciationsCompanion copyWith({
    Value<String>? word,
    Value<String>? replacement,
    Value<bool>? matchCase,
    Value<int>? rowid,
  }) {
    return PronunciationsCompanion(
      word: word ?? this.word,
      replacement: replacement ?? this.replacement,
      matchCase: matchCase ?? this.matchCase,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (word.present) {
      map['word'] = Variable<String>(word.value);
    }
    if (replacement.present) {
      map['replacement'] = Variable<String>(replacement.value);
    }
    if (matchCase.present) {
      map['match_case'] = Variable<bool>(matchCase.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PronunciationsCompanion(')
          ..write('word: $word, ')
          ..write('replacement: $replacement, ')
          ..write('matchCase: $matchCase, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoriteVoicesTable extends FavoriteVoices
    with TableInfo<$FavoriteVoicesTable, FavoriteVoice> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoriteVoicesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _voiceIdMeta = const VerificationMeta(
    'voiceId',
  );
  @override
  late final GeneratedColumn<String> voiceId = GeneratedColumn<String>(
    'voice_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [voiceId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorite_voices';
  @override
  VerificationContext validateIntegrity(
    Insertable<FavoriteVoice> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('voice_id')) {
      context.handle(
        _voiceIdMeta,
        voiceId.isAcceptableOrUnknown(data['voice_id']!, _voiceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_voiceIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {voiceId};
  @override
  FavoriteVoice map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoriteVoice(
      voiceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}voice_id'],
      )!,
    );
  }

  @override
  $FavoriteVoicesTable createAlias(String alias) {
    return $FavoriteVoicesTable(attachedDatabase, alias);
  }
}

class FavoriteVoice extends DataClass implements Insertable<FavoriteVoice> {
  final String voiceId;
  const FavoriteVoice({required this.voiceId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['voice_id'] = Variable<String>(voiceId);
    return map;
  }

  FavoriteVoicesCompanion toCompanion(bool nullToAbsent) {
    return FavoriteVoicesCompanion(voiceId: Value(voiceId));
  }

  factory FavoriteVoice.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoriteVoice(voiceId: serializer.fromJson<String>(json['voiceId']));
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'voiceId': serializer.toJson<String>(voiceId)};
  }

  FavoriteVoice copyWith({String? voiceId}) =>
      FavoriteVoice(voiceId: voiceId ?? this.voiceId);
  FavoriteVoice copyWithCompanion(FavoriteVoicesCompanion data) {
    return FavoriteVoice(
      voiceId: data.voiceId.present ? data.voiceId.value : this.voiceId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteVoice(')
          ..write('voiceId: $voiceId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => voiceId.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoriteVoice && other.voiceId == this.voiceId);
}

class FavoriteVoicesCompanion extends UpdateCompanion<FavoriteVoice> {
  final Value<String> voiceId;
  final Value<int> rowid;
  const FavoriteVoicesCompanion({
    this.voiceId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoriteVoicesCompanion.insert({
    required String voiceId,
    this.rowid = const Value.absent(),
  }) : voiceId = Value(voiceId);
  static Insertable<FavoriteVoice> custom({
    Expression<String>? voiceId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (voiceId != null) 'voice_id': voiceId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoriteVoicesCompanion copyWith({
    Value<String>? voiceId,
    Value<int>? rowid,
  }) {
    return FavoriteVoicesCompanion(
      voiceId: voiceId ?? this.voiceId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (voiceId.present) {
      map['voice_id'] = Variable<String>(voiceId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteVoicesCompanion(')
          ..write('voiceId: $voiceId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TurnDraftsTable extends TurnDrafts
    with TableInfo<$TurnDraftsTable, TurnDraftRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TurnDraftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES projects (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _characterIdMeta = const VerificationMeta(
    'characterId',
  );
  @override
  late final GeneratedColumn<int> characterId = GeneratedColumn<int>(
    'character_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES characters (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [projectId, characterId, content];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'turn_drafts';
  @override
  VerificationContext validateIntegrity(
    Insertable<TurnDraftRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    }
    if (data.containsKey('character_id')) {
      context.handle(
        _characterIdMeta,
        characterId.isAcceptableOrUnknown(
          data['character_id']!,
          _characterIdMeta,
        ),
      );
    }
    if (data.containsKey('text')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['text']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {projectId};
  @override
  TurnDraftRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TurnDraftRow(
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}project_id'],
      )!,
      characterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}character_id'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
    );
  }

  @override
  $TurnDraftsTable createAlias(String alias) {
    return $TurnDraftsTable(attachedDatabase, alias);
  }
}

class TurnDraftRow extends DataClass implements Insertable<TurnDraftRow> {
  final int projectId;

  /// Người nói giáo viên tự chọn.
  final int? characterId;
  final String content;
  const TurnDraftRow({
    required this.projectId,
    this.characterId,
    required this.content,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['project_id'] = Variable<int>(projectId);
    if (!nullToAbsent || characterId != null) {
      map['character_id'] = Variable<int>(characterId);
    }
    map['text'] = Variable<String>(content);
    return map;
  }

  TurnDraftsCompanion toCompanion(bool nullToAbsent) {
    return TurnDraftsCompanion(
      projectId: Value(projectId),
      characterId: characterId == null && nullToAbsent
          ? const Value.absent()
          : Value(characterId),
      content: Value(content),
    );
  }

  factory TurnDraftRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TurnDraftRow(
      projectId: serializer.fromJson<int>(json['projectId']),
      characterId: serializer.fromJson<int?>(json['characterId']),
      content: serializer.fromJson<String>(json['content']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'projectId': serializer.toJson<int>(projectId),
      'characterId': serializer.toJson<int?>(characterId),
      'content': serializer.toJson<String>(content),
    };
  }

  TurnDraftRow copyWith({
    int? projectId,
    Value<int?> characterId = const Value.absent(),
    String? content,
  }) => TurnDraftRow(
    projectId: projectId ?? this.projectId,
    characterId: characterId.present ? characterId.value : this.characterId,
    content: content ?? this.content,
  );
  TurnDraftRow copyWithCompanion(TurnDraftsCompanion data) {
    return TurnDraftRow(
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      characterId: data.characterId.present
          ? data.characterId.value
          : this.characterId,
      content: data.content.present ? data.content.value : this.content,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TurnDraftRow(')
          ..write('projectId: $projectId, ')
          ..write('characterId: $characterId, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(projectId, characterId, content);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TurnDraftRow &&
          other.projectId == this.projectId &&
          other.characterId == this.characterId &&
          other.content == this.content);
}

class TurnDraftsCompanion extends UpdateCompanion<TurnDraftRow> {
  final Value<int> projectId;
  final Value<int?> characterId;
  final Value<String> content;
  const TurnDraftsCompanion({
    this.projectId = const Value.absent(),
    this.characterId = const Value.absent(),
    this.content = const Value.absent(),
  });
  TurnDraftsCompanion.insert({
    this.projectId = const Value.absent(),
    this.characterId = const Value.absent(),
    required String content,
  }) : content = Value(content);
  static Insertable<TurnDraftRow> custom({
    Expression<int>? projectId,
    Expression<int>? characterId,
    Expression<String>? content,
  }) {
    return RawValuesInsertable({
      if (projectId != null) 'project_id': projectId,
      if (characterId != null) 'character_id': characterId,
      if (content != null) 'text': content,
    });
  }

  TurnDraftsCompanion copyWith({
    Value<int>? projectId,
    Value<int?>? characterId,
    Value<String>? content,
  }) {
    return TurnDraftsCompanion(
      projectId: projectId ?? this.projectId,
      characterId: characterId ?? this.characterId,
      content: content ?? this.content,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (characterId.present) {
      map['character_id'] = Variable<int>(characterId.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TurnDraftsCompanion(')
          ..write('projectId: $projectId, ')
          ..write('characterId: $characterId, ')
          ..write('content: $content')
          ..write(')'))
        .toString();
  }
}

class $ProjectAudiosTable extends ProjectAudios
    with TableInfo<$ProjectAudiosTable, ProjectAudioRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectAudiosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _projectIdMeta = const VerificationMeta(
    'projectId',
  );
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
    'project_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES projects (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _directoryMeta = const VerificationMeta(
    'directory',
  );
  @override
  late final GeneratedColumn<String> directory = GeneratedColumn<String>(
    'directory',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelIdMeta = const VerificationMeta(
    'modelId',
  );
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
    'model_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isStaleMeta = const VerificationMeta(
    'isStale',
  );
  @override
  late final GeneratedColumn<bool> isStale = GeneratedColumn<bool>(
    'is_stale',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_stale" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _settingsJsonMeta = const VerificationMeta(
    'settingsJson',
  );
  @override
  late final GeneratedColumn<String> settingsJson = GeneratedColumn<String>(
    'settings_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _dictionaryJsonMeta = const VerificationMeta(
    'dictionaryJson',
  );
  @override
  late final GeneratedColumn<String> dictionaryJson = GeneratedColumn<String>(
    'dictionary_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _staleAnnouncementsMeta =
      const VerificationMeta('staleAnnouncements');
  @override
  late final GeneratedColumn<String> staleAnnouncements =
      GeneratedColumn<String>(
        'stale_announcements',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(''),
      );
  @override
  List<GeneratedColumn> get $columns => [
    projectId,
    directory,
    durationMs,
    modelId,
    isStale,
    createdAt,
    positionMs,
    settingsJson,
    dictionaryJson,
    staleAnnouncements,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'project_audios';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProjectAudioRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('project_id')) {
      context.handle(
        _projectIdMeta,
        projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta),
      );
    }
    if (data.containsKey('directory')) {
      context.handle(
        _directoryMeta,
        directory.isAcceptableOrUnknown(data['directory']!, _directoryMeta),
      );
    } else if (isInserting) {
      context.missing(_directoryMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(
        _modelIdMeta,
        modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('is_stale')) {
      context.handle(
        _isStaleMeta,
        isStale.isAcceptableOrUnknown(data['is_stale']!, _isStaleMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    }
    if (data.containsKey('settings_json')) {
      context.handle(
        _settingsJsonMeta,
        settingsJson.isAcceptableOrUnknown(
          data['settings_json']!,
          _settingsJsonMeta,
        ),
      );
    }
    if (data.containsKey('dictionary_json')) {
      context.handle(
        _dictionaryJsonMeta,
        dictionaryJson.isAcceptableOrUnknown(
          data['dictionary_json']!,
          _dictionaryJsonMeta,
        ),
      );
    }
    if (data.containsKey('stale_announcements')) {
      context.handle(
        _staleAnnouncementsMeta,
        staleAnnouncements.isAcceptableOrUnknown(
          data['stale_announcements']!,
          _staleAnnouncementsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {projectId};
  @override
  ProjectAudioRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProjectAudioRow(
      projectId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}project_id'],
      )!,
      directory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}directory'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      modelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model_id'],
      )!,
      isStale: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_stale'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      settingsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settings_json'],
      )!,
      dictionaryJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dictionary_json'],
      )!,
      staleAnnouncements: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stale_announcements'],
      )!,
    );
  }

  @override
  $ProjectAudiosTable createAlias(String alias) {
    return $ProjectAudiosTable(attachedDatabase, alias);
  }
}

class ProjectAudioRow extends DataClass implements Insertable<ProjectAudioRow> {
  final int projectId;

  /// Tên thư mục chứa WAV và `timeline.json`, xem `ProjectAudioStore`.
  final String directory;
  final int durationMs;

  /// Model đã đọc bài này.
  final String modelId;

  /// Bài đã đổi sau khi tạo.
  final bool isStale;
  final DateTime createdAt;

  /// Chỗ đang nghe dở, 0 khi chưa nghe hoặc đã nghe hết.
  final int positionMs;

  /// Tuỳ chỉnh lúc tạo, cùng dạng với `projects.settings_json`.
  final String settingsJson;

  /// Các mục của từ điển phát âm mà bản này đã dùng, xem `encodeRules`.
  final String dictionaryJson;

  /// Tên các câu dẫn nghe khác đi vì từ điển phát âm đã đổi, cách nhau dấu phẩy.
  /// Được tính lại mỗi khi từ điển đổi, nên đổi về như cũ thì lại rỗng.
  final String staleAnnouncements;
  const ProjectAudioRow({
    required this.projectId,
    required this.directory,
    required this.durationMs,
    required this.modelId,
    required this.isStale,
    required this.createdAt,
    required this.positionMs,
    required this.settingsJson,
    required this.dictionaryJson,
    required this.staleAnnouncements,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['project_id'] = Variable<int>(projectId);
    map['directory'] = Variable<String>(directory);
    map['duration_ms'] = Variable<int>(durationMs);
    map['model_id'] = Variable<String>(modelId);
    map['is_stale'] = Variable<bool>(isStale);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['position_ms'] = Variable<int>(positionMs);
    map['settings_json'] = Variable<String>(settingsJson);
    map['dictionary_json'] = Variable<String>(dictionaryJson);
    map['stale_announcements'] = Variable<String>(staleAnnouncements);
    return map;
  }

  ProjectAudiosCompanion toCompanion(bool nullToAbsent) {
    return ProjectAudiosCompanion(
      projectId: Value(projectId),
      directory: Value(directory),
      durationMs: Value(durationMs),
      modelId: Value(modelId),
      isStale: Value(isStale),
      createdAt: Value(createdAt),
      positionMs: Value(positionMs),
      settingsJson: Value(settingsJson),
      dictionaryJson: Value(dictionaryJson),
      staleAnnouncements: Value(staleAnnouncements),
    );
  }

  factory ProjectAudioRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProjectAudioRow(
      projectId: serializer.fromJson<int>(json['projectId']),
      directory: serializer.fromJson<String>(json['directory']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      modelId: serializer.fromJson<String>(json['modelId']),
      isStale: serializer.fromJson<bool>(json['isStale']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      settingsJson: serializer.fromJson<String>(json['settingsJson']),
      dictionaryJson: serializer.fromJson<String>(json['dictionaryJson']),
      staleAnnouncements: serializer.fromJson<String>(
        json['staleAnnouncements'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'projectId': serializer.toJson<int>(projectId),
      'directory': serializer.toJson<String>(directory),
      'durationMs': serializer.toJson<int>(durationMs),
      'modelId': serializer.toJson<String>(modelId),
      'isStale': serializer.toJson<bool>(isStale),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'positionMs': serializer.toJson<int>(positionMs),
      'settingsJson': serializer.toJson<String>(settingsJson),
      'dictionaryJson': serializer.toJson<String>(dictionaryJson),
      'staleAnnouncements': serializer.toJson<String>(staleAnnouncements),
    };
  }

  ProjectAudioRow copyWith({
    int? projectId,
    String? directory,
    int? durationMs,
    String? modelId,
    bool? isStale,
    DateTime? createdAt,
    int? positionMs,
    String? settingsJson,
    String? dictionaryJson,
    String? staleAnnouncements,
  }) => ProjectAudioRow(
    projectId: projectId ?? this.projectId,
    directory: directory ?? this.directory,
    durationMs: durationMs ?? this.durationMs,
    modelId: modelId ?? this.modelId,
    isStale: isStale ?? this.isStale,
    createdAt: createdAt ?? this.createdAt,
    positionMs: positionMs ?? this.positionMs,
    settingsJson: settingsJson ?? this.settingsJson,
    dictionaryJson: dictionaryJson ?? this.dictionaryJson,
    staleAnnouncements: staleAnnouncements ?? this.staleAnnouncements,
  );
  ProjectAudioRow copyWithCompanion(ProjectAudiosCompanion data) {
    return ProjectAudioRow(
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      directory: data.directory.present ? data.directory.value : this.directory,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      isStale: data.isStale.present ? data.isStale.value : this.isStale,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      settingsJson: data.settingsJson.present
          ? data.settingsJson.value
          : this.settingsJson,
      dictionaryJson: data.dictionaryJson.present
          ? data.dictionaryJson.value
          : this.dictionaryJson,
      staleAnnouncements: data.staleAnnouncements.present
          ? data.staleAnnouncements.value
          : this.staleAnnouncements,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProjectAudioRow(')
          ..write('projectId: $projectId, ')
          ..write('directory: $directory, ')
          ..write('durationMs: $durationMs, ')
          ..write('modelId: $modelId, ')
          ..write('isStale: $isStale, ')
          ..write('createdAt: $createdAt, ')
          ..write('positionMs: $positionMs, ')
          ..write('settingsJson: $settingsJson, ')
          ..write('dictionaryJson: $dictionaryJson, ')
          ..write('staleAnnouncements: $staleAnnouncements')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    projectId,
    directory,
    durationMs,
    modelId,
    isStale,
    createdAt,
    positionMs,
    settingsJson,
    dictionaryJson,
    staleAnnouncements,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProjectAudioRow &&
          other.projectId == this.projectId &&
          other.directory == this.directory &&
          other.durationMs == this.durationMs &&
          other.modelId == this.modelId &&
          other.isStale == this.isStale &&
          other.createdAt == this.createdAt &&
          other.positionMs == this.positionMs &&
          other.settingsJson == this.settingsJson &&
          other.dictionaryJson == this.dictionaryJson &&
          other.staleAnnouncements == this.staleAnnouncements);
}

class ProjectAudiosCompanion extends UpdateCompanion<ProjectAudioRow> {
  final Value<int> projectId;
  final Value<String> directory;
  final Value<int> durationMs;
  final Value<String> modelId;
  final Value<bool> isStale;
  final Value<DateTime> createdAt;
  final Value<int> positionMs;
  final Value<String> settingsJson;
  final Value<String> dictionaryJson;
  final Value<String> staleAnnouncements;
  const ProjectAudiosCompanion({
    this.projectId = const Value.absent(),
    this.directory = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.modelId = const Value.absent(),
    this.isStale = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.settingsJson = const Value.absent(),
    this.dictionaryJson = const Value.absent(),
    this.staleAnnouncements = const Value.absent(),
  });
  ProjectAudiosCompanion.insert({
    this.projectId = const Value.absent(),
    required String directory,
    required int durationMs,
    required String modelId,
    this.isStale = const Value.absent(),
    required DateTime createdAt,
    this.positionMs = const Value.absent(),
    this.settingsJson = const Value.absent(),
    this.dictionaryJson = const Value.absent(),
    this.staleAnnouncements = const Value.absent(),
  }) : directory = Value(directory),
       durationMs = Value(durationMs),
       modelId = Value(modelId),
       createdAt = Value(createdAt);
  static Insertable<ProjectAudioRow> custom({
    Expression<int>? projectId,
    Expression<String>? directory,
    Expression<int>? durationMs,
    Expression<String>? modelId,
    Expression<bool>? isStale,
    Expression<DateTime>? createdAt,
    Expression<int>? positionMs,
    Expression<String>? settingsJson,
    Expression<String>? dictionaryJson,
    Expression<String>? staleAnnouncements,
  }) {
    return RawValuesInsertable({
      if (projectId != null) 'project_id': projectId,
      if (directory != null) 'directory': directory,
      if (durationMs != null) 'duration_ms': durationMs,
      if (modelId != null) 'model_id': modelId,
      if (isStale != null) 'is_stale': isStale,
      if (createdAt != null) 'created_at': createdAt,
      if (positionMs != null) 'position_ms': positionMs,
      if (settingsJson != null) 'settings_json': settingsJson,
      if (dictionaryJson != null) 'dictionary_json': dictionaryJson,
      if (staleAnnouncements != null) 'stale_announcements': staleAnnouncements,
    });
  }

  ProjectAudiosCompanion copyWith({
    Value<int>? projectId,
    Value<String>? directory,
    Value<int>? durationMs,
    Value<String>? modelId,
    Value<bool>? isStale,
    Value<DateTime>? createdAt,
    Value<int>? positionMs,
    Value<String>? settingsJson,
    Value<String>? dictionaryJson,
    Value<String>? staleAnnouncements,
  }) {
    return ProjectAudiosCompanion(
      projectId: projectId ?? this.projectId,
      directory: directory ?? this.directory,
      durationMs: durationMs ?? this.durationMs,
      modelId: modelId ?? this.modelId,
      isStale: isStale ?? this.isStale,
      createdAt: createdAt ?? this.createdAt,
      positionMs: positionMs ?? this.positionMs,
      settingsJson: settingsJson ?? this.settingsJson,
      dictionaryJson: dictionaryJson ?? this.dictionaryJson,
      staleAnnouncements: staleAnnouncements ?? this.staleAnnouncements,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (directory.present) {
      map['directory'] = Variable<String>(directory.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (isStale.present) {
      map['is_stale'] = Variable<bool>(isStale.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (settingsJson.present) {
      map['settings_json'] = Variable<String>(settingsJson.value);
    }
    if (dictionaryJson.present) {
      map['dictionary_json'] = Variable<String>(dictionaryJson.value);
    }
    if (staleAnnouncements.present) {
      map['stale_announcements'] = Variable<String>(staleAnnouncements.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectAudiosCompanion(')
          ..write('projectId: $projectId, ')
          ..write('directory: $directory, ')
          ..write('durationMs: $durationMs, ')
          ..write('modelId: $modelId, ')
          ..write('isStale: $isStale, ')
          ..write('createdAt: $createdAt, ')
          ..write('positionMs: $positionMs, ')
          ..write('settingsJson: $settingsJson, ')
          ..write('dictionaryJson: $dictionaryJson, ')
          ..write('staleAnnouncements: $staleAnnouncements')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingRow extends DataClass implements Insertable<AppSettingRow> {
  final String key;
  final String value;
  const AppSettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSettingRow copyWith({String? key, String? value}) =>
      AppSettingRow(key: key ?? this.key, value: value ?? this.value);
  AppSettingRow copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ProjectsTable projects = $ProjectsTable(this);
  late final $CharactersTable characters = $CharactersTable(this);
  late final $SegmentsTable segments = $SegmentsTable(this);
  late final $AudioCacheTable audioCache = $AudioCacheTable(this);
  late final $ExportsTable exports = $ExportsTable(this);
  late final $PronunciationsTable pronunciations = $PronunciationsTable(this);
  late final $FavoriteVoicesTable favoriteVoices = $FavoriteVoicesTable(this);
  late final $TurnDraftsTable turnDrafts = $TurnDraftsTable(this);
  late final $ProjectAudiosTable projectAudios = $ProjectAudiosTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final Index charactersByProject = Index(
    'characters_by_project',
    'CREATE INDEX characters_by_project ON characters (project_id, "order")',
  );
  late final Index segmentsByProject = Index(
    'segments_by_project',
    'CREATE INDEX segments_by_project ON segments (project_id, "order")',
  );
  late final Index segmentsByCharacter = Index(
    'segments_by_character',
    'CREATE INDEX segments_by_character ON segments (character_id)',
  );
  late final Index exportsByProject = Index(
    'exports_by_project',
    'CREATE INDEX exports_by_project ON exports (project_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    projects,
    characters,
    segments,
    audioCache,
    exports,
    pronunciations,
    favoriteVoices,
    turnDrafts,
    projectAudios,
    appSettings,
    charactersByProject,
    segmentsByProject,
    segmentsByCharacter,
    exportsByProject,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('characters', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('segments', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('exports', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('turn_drafts', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'characters',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('turn_drafts', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'projects',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('project_audios', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ProjectsTableCreateCompanionBuilder = ProjectsCompanion Function({
  Value<int> id,
  required String title,
  required ProjectType type,
  required ProjectAccent accent,
  Value<String?> voiceId,
  Value<String> settingsJson,
  required DateTime createdAt,
  required DateTime updatedAt,
});
typedef $$ProjectsTableUpdateCompanionBuilder = ProjectsCompanion Function({
  Value<int> id,
  Value<String> title,
  Value<ProjectType> type,
  Value<ProjectAccent> accent,
  Value<String?> voiceId,
  Value<String> settingsJson,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
});

final class $$ProjectsTableReferences
    extends BaseReferences<_$AppDatabase, $ProjectsTable, Project> {
  $$ProjectsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CharactersTable, List<Character>>
  _charactersRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.characters,
    aliasName: 'projects__id__characters__project_id',
  );

  $$CharactersTableProcessedTableManager get charactersRefs {
    final manager = $$CharactersTableTableManager(
      $_db,
      $_db.characters,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_charactersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SegmentsTable, List<Segment>> _segmentsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.segments,
    aliasName: 'projects__id__segments__project_id',
  );

  $$SegmentsTableProcessedTableManager get segmentsRefs {
    final manager = $$SegmentsTableTableManager(
      $_db,
      $_db.segments,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_segmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ExportsTable, List<ExportRecord>>
  _exportsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.exports,
    aliasName: 'projects__id__exports__project_id',
  );

  $$ExportsTableProcessedTableManager get exportsRefs {
    final manager = $$ExportsTableTableManager(
      $_db,
      $_db.exports,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_exportsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TurnDraftsTable, List<TurnDraftRow>>
  _turnDraftsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.turnDrafts,
    aliasName: 'projects__id__turn_drafts__project_id',
  );

  $$TurnDraftsTableProcessedTableManager get turnDraftsRefs {
    final manager = $$TurnDraftsTableTableManager(
      $_db,
      $_db.turnDrafts,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_turnDraftsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ProjectAudiosTable, List<ProjectAudioRow>>
  _projectAudiosRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.projectAudios,
    aliasName: 'projects__id__project_audios__project_id',
  );

  $$ProjectAudiosTableProcessedTableManager get projectAudiosRefs {
    final manager = $$ProjectAudiosTableTableManager(
      $_db,
      $_db.projectAudios,
    ).filter((f) => f.projectId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_projectAudiosRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ProjectType, ProjectType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<ProjectAccent, ProjectAccent, String>
  get accent => $composableBuilder(
    column: $table.accent,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get voiceId => $composableBuilder(
    column: $table.voiceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settingsJson => $composableBuilder(
    column: $table.settingsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> charactersRefs(
    Expression<bool> Function($$CharactersTableFilterComposer f) f,
  ) {
    final $$CharactersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableFilterComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> segmentsRefs(
    Expression<bool> Function($$SegmentsTableFilterComposer f) f,
  ) {
    final $$SegmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableFilterComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> exportsRefs(
    Expression<bool> Function($$ExportsTableFilterComposer f) f,
  ) {
    final $$ExportsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exports,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExportsTableFilterComposer(
            $db: $db,
            $table: $db.exports,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> turnDraftsRefs(
    Expression<bool> Function($$TurnDraftsTableFilterComposer f) f,
  ) {
    final $$TurnDraftsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.turnDrafts,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TurnDraftsTableFilterComposer(
            $db: $db,
            $table: $db.turnDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> projectAudiosRefs(
    Expression<bool> Function($$ProjectAudiosTableFilterComposer f) f,
  ) {
    final $$ProjectAudiosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.projectAudios,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectAudiosTableFilterComposer(
            $db: $db,
            $table: $db.projectAudios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accent => $composableBuilder(
    column: $table.accent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get voiceId => $composableBuilder(
    column: $table.voiceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settingsJson => $composableBuilder(
    column: $table.settingsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ProjectType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ProjectAccent, String> get accent =>
      $composableBuilder(column: $table.accent, builder: (column) => column);

  GeneratedColumn<String> get voiceId =>
      $composableBuilder(column: $table.voiceId, builder: (column) => column);

  GeneratedColumn<String> get settingsJson => $composableBuilder(
    column: $table.settingsJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> charactersRefs<T extends Object>(
    Expression<T> Function($$CharactersTableAnnotationComposer a) f,
  ) {
    final $$CharactersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableAnnotationComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> segmentsRefs<T extends Object>(
    Expression<T> Function($$SegmentsTableAnnotationComposer a) f,
  ) {
    final $$SegmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> exportsRefs<T extends Object>(
    Expression<T> Function($$ExportsTableAnnotationComposer a) f,
  ) {
    final $$ExportsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.exports,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExportsTableAnnotationComposer(
            $db: $db,
            $table: $db.exports,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> turnDraftsRefs<T extends Object>(
    Expression<T> Function($$TurnDraftsTableAnnotationComposer a) f,
  ) {
    final $$TurnDraftsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.turnDrafts,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TurnDraftsTableAnnotationComposer(
            $db: $db,
            $table: $db.turnDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> projectAudiosRefs<T extends Object>(
    Expression<T> Function($$ProjectAudiosTableAnnotationComposer a) f,
  ) {
    final $$ProjectAudiosTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.projectAudios,
      getReferencedColumn: (t) => t.projectId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectAudiosTableAnnotationComposer(
            $db: $db,
            $table: $db.projectAudios,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectsTable,
          Project,
          $$ProjectsTableFilterComposer,
          $$ProjectsTableOrderingComposer,
          $$ProjectsTableAnnotationComposer,
          $$ProjectsTableCreateCompanionBuilder,
          $$ProjectsTableUpdateCompanionBuilder,
          (Project, $$ProjectsTableReferences),
          Project,
          PrefetchHooks Function({
            bool charactersRefs,
            bool segmentsRefs,
            bool exportsRefs,
            bool turnDraftsRefs,
            bool projectAudiosRefs,
          })
        > {
  $$ProjectsTableTableManager(_$AppDatabase db, $ProjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<ProjectType> type = const Value.absent(),
                Value<ProjectAccent> accent = const Value.absent(),
                Value<String?> voiceId = const Value.absent(),
                Value<String> settingsJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
              }) => ProjectsCompanion(
                id: id,
                title: title,
                type: type,
                accent: accent,
                voiceId: voiceId,
                settingsJson: settingsJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String title,
                required ProjectType type,
                required ProjectAccent accent,
                Value<String?> voiceId = const Value.absent(),
                Value<String> settingsJson = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
              }) => ProjectsCompanion.insert(
                id: id,
                title: title,
                type: type,
                accent: accent,
                voiceId: voiceId,
                settingsJson: settingsJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProjectsTable, Project>(table),
                  $$ProjectsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                charactersRefs = false,
                segmentsRefs = false,
                exportsRefs = false,
                turnDraftsRefs = false,
                projectAudiosRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (charactersRefs) db.characters,
                    if (segmentsRefs) db.segments,
                    if (exportsRefs) db.exports,
                    if (turnDraftsRefs) db.turnDrafts,
                    if (projectAudiosRefs) db.projectAudios,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (charactersRefs)
                        await $_getPrefetchedDataByColumns<
                          Project,
                          $ProjectsTable,
                          Character,
                          $CharactersTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProjectsTableReferences
                              ._charactersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).charactersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'project_id',
                          typedResults: items,
                        ),
                      if (segmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Project,
                          $ProjectsTable,
                          Segment,
                          $SegmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProjectsTableReferences
                              ._segmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).segmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'project_id',
                          typedResults: items,
                        ),
                      if (exportsRefs)
                        await $_getPrefetchedDataByColumns<
                          Project,
                          $ProjectsTable,
                          ExportRecord,
                          $ExportsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProjectsTableReferences
                              ._exportsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).exportsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'project_id',
                          typedResults: items,
                        ),
                      if (turnDraftsRefs)
                        await $_getPrefetchedDataByColumns<
                          Project,
                          $ProjectsTable,
                          TurnDraftRow,
                          $TurnDraftsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProjectsTableReferences
                              ._turnDraftsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).turnDraftsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'project_id',
                          typedResults: items,
                        ),
                      if (projectAudiosRefs)
                        await $_getPrefetchedDataByColumns<
                          Project,
                          $ProjectsTable,
                          ProjectAudioRow,
                          $ProjectAudiosTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProjectsTableReferences
                              ._projectAudiosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProjectsTableReferences(
                                db,
                                table,
                                p0,
                              ).projectAudiosRefs,
                          currentColumn: 'id',
                          referencedColumn: 'project_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectsTable,
      Project,
      $$ProjectsTableFilterComposer,
      $$ProjectsTableOrderingComposer,
      $$ProjectsTableAnnotationComposer,
      $$ProjectsTableCreateCompanionBuilder,
      $$ProjectsTableUpdateCompanionBuilder,
      (Project, $$ProjectsTableReferences),
      Project,
      PrefetchHooks Function({
        bool charactersRefs,
        bool segmentsRefs,
        bool exportsRefs,
        bool turnDraftsRefs,
        bool projectAudiosRefs,
      })
    >;
typedef $$CharactersTableCreateCompanionBuilder = CharactersCompanion Function({
  Value<int> id,
  required int projectId,
  required String name,
  Value<String?> voiceId,
  required int order,
  required int colorIndex,
  Value<int> speedOffset,
});
typedef $$CharactersTableUpdateCompanionBuilder = CharactersCompanion Function({
  Value<int> id,
  Value<int> projectId,
  Value<String> name,
  Value<String?> voiceId,
  Value<int> order,
  Value<int> colorIndex,
  Value<int> speedOffset,
});

final class $$CharactersTableReferences
    extends BaseReferences<_$AppDatabase, $CharactersTable, Character> {
  $$CharactersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjectsTable _projectIdTable(_$AppDatabase db) =>
      db.projects.createAlias('characters__project_id__projects__id');

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<int>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$SegmentsTable, List<Segment>> _segmentsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.segments,
    aliasName: 'characters__id__segments__character_id',
  );

  $$SegmentsTableProcessedTableManager get segmentsRefs {
    final manager = $$SegmentsTableTableManager(
      $_db,
      $_db.segments,
    ).filter((f) => f.characterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_segmentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TurnDraftsTable, List<TurnDraftRow>>
  _turnDraftsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.turnDrafts,
    aliasName: 'characters__id__turn_drafts__character_id',
  );

  $$TurnDraftsTableProcessedTableManager get turnDraftsRefs {
    final manager = $$TurnDraftsTableTableManager(
      $_db,
      $_db.turnDrafts,
    ).filter((f) => f.characterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_turnDraftsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CharactersTableFilterComposer
    extends Composer<_$AppDatabase, $CharactersTable> {
  $$CharactersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get voiceId => $composableBuilder(
    column: $table.voiceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorIndex => $composableBuilder(
    column: $table.colorIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get speedOffset => $composableBuilder(
    column: $table.speedOffset,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> segmentsRefs(
    Expression<bool> Function($$SegmentsTableFilterComposer f) f,
  ) {
    final $$SegmentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.characterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableFilterComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> turnDraftsRefs(
    Expression<bool> Function($$TurnDraftsTableFilterComposer f) f,
  ) {
    final $$TurnDraftsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.turnDrafts,
      getReferencedColumn: (t) => t.characterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TurnDraftsTableFilterComposer(
            $db: $db,
            $table: $db.turnDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CharactersTableOrderingComposer
    extends Composer<_$AppDatabase, $CharactersTable> {
  $$CharactersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get voiceId => $composableBuilder(
    column: $table.voiceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorIndex => $composableBuilder(
    column: $table.colorIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get speedOffset => $composableBuilder(
    column: $table.speedOffset,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CharactersTableAnnotationComposer
    extends Composer<_$AppDatabase, $CharactersTable> {
  $$CharactersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get voiceId =>
      $composableBuilder(column: $table.voiceId, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get colorIndex => $composableBuilder(
    column: $table.colorIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get speedOffset => $composableBuilder(
    column: $table.speedOffset,
    builder: (column) => column,
  );

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> segmentsRefs<T extends Object>(
    Expression<T> Function($$SegmentsTableAnnotationComposer a) f,
  ) {
    final $$SegmentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.segments,
      getReferencedColumn: (t) => t.characterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SegmentsTableAnnotationComposer(
            $db: $db,
            $table: $db.segments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> turnDraftsRefs<T extends Object>(
    Expression<T> Function($$TurnDraftsTableAnnotationComposer a) f,
  ) {
    final $$TurnDraftsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.turnDrafts,
      getReferencedColumn: (t) => t.characterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TurnDraftsTableAnnotationComposer(
            $db: $db,
            $table: $db.turnDrafts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CharactersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CharactersTable,
          Character,
          $$CharactersTableFilterComposer,
          $$CharactersTableOrderingComposer,
          $$CharactersTableAnnotationComposer,
          $$CharactersTableCreateCompanionBuilder,
          $$CharactersTableUpdateCompanionBuilder,
          (Character, $$CharactersTableReferences),
          Character,
          PrefetchHooks Function({
            bool projectId,
            bool segmentsRefs,
            bool turnDraftsRefs,
          })
        > {
  $$CharactersTableTableManager(_$AppDatabase db, $CharactersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CharactersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CharactersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CharactersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> projectId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> voiceId = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> colorIndex = const Value.absent(),
                Value<int> speedOffset = const Value.absent(),
              }) => CharactersCompanion(
                id: id,
                projectId: projectId,
                name: name,
                voiceId: voiceId,
                order: order,
                colorIndex: colorIndex,
                speedOffset: speedOffset,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int projectId,
                required String name,
                Value<String?> voiceId = const Value.absent(),
                required int order,
                required int colorIndex,
                Value<int> speedOffset = const Value.absent(),
              }) => CharactersCompanion.insert(
                id: id,
                projectId: projectId,
                name: name,
                voiceId: voiceId,
                order: order,
                colorIndex: colorIndex,
                speedOffset: speedOffset,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CharactersTable, Character>(table),
                  $$CharactersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                projectId = false,
                segmentsRefs = false,
                turnDraftsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (segmentsRefs) db.segments,
                    if (turnDraftsRefs) db.turnDrafts,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (projectId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.projectId,
                            referencedTable: $$CharactersTableReferences
                                ._projectIdTable(db),
                            referencedColumn: $$CharactersTableReferences
                                ._projectIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (segmentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Character,
                          $CharactersTable,
                          Segment,
                          $SegmentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CharactersTableReferences
                              ._segmentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CharactersTableReferences(
                                db,
                                table,
                                p0,
                              ).segmentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'character_id',
                          typedResults: items,
                        ),
                      if (turnDraftsRefs)
                        await $_getPrefetchedDataByColumns<
                          Character,
                          $CharactersTable,
                          TurnDraftRow,
                          $TurnDraftsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CharactersTableReferences
                              ._turnDraftsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CharactersTableReferences(
                                db,
                                table,
                                p0,
                              ).turnDraftsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'character_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CharactersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CharactersTable,
      Character,
      $$CharactersTableFilterComposer,
      $$CharactersTableOrderingComposer,
      $$CharactersTableAnnotationComposer,
      $$CharactersTableCreateCompanionBuilder,
      $$CharactersTableUpdateCompanionBuilder,
      (Character, $$CharactersTableReferences),
      Character,
      PrefetchHooks Function({
        bool projectId,
        bool segmentsRefs,
        bool turnDraftsRefs,
      })
    >;
typedef $$SegmentsTableCreateCompanionBuilder = SegmentsCompanion Function({
  Value<int> id,
  required int projectId,
  Value<int?> characterId,
  required String content,
  required int order,
  required int paragraphIndex,
  Value<bool> audioStale,
  Value<int?> renderedSpeed,
  Value<bool> dictionaryStale,
});
typedef $$SegmentsTableUpdateCompanionBuilder = SegmentsCompanion Function({
  Value<int> id,
  Value<int> projectId,
  Value<int?> characterId,
  Value<String> content,
  Value<int> order,
  Value<int> paragraphIndex,
  Value<bool> audioStale,
  Value<int?> renderedSpeed,
  Value<bool> dictionaryStale,
});

final class $$SegmentsTableReferences
    extends BaseReferences<_$AppDatabase, $SegmentsTable, Segment> {
  $$SegmentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjectsTable _projectIdTable(_$AppDatabase db) =>
      db.projects.createAlias('segments__project_id__projects__id');

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<int>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CharactersTable _characterIdTable(_$AppDatabase db) =>
      db.characters.createAlias('segments__character_id__characters__id');

  $$CharactersTableProcessedTableManager? get characterId {
    final $_column = $_itemColumn<int>('character_id');
    if ($_column == null) return null;
    final manager = $$CharactersTableTableManager(
      $_db,
      $_db.characters,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_characterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SegmentsTableFilterComposer
    extends Composer<_$AppDatabase, $SegmentsTable> {
  $$SegmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get paragraphIndex => $composableBuilder(
    column: $table.paragraphIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get audioStale => $composableBuilder(
    column: $table.audioStale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get renderedSpeed => $composableBuilder(
    column: $table.renderedSpeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dictionaryStale => $composableBuilder(
    column: $table.dictionaryStale,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CharactersTableFilterComposer get characterId {
    final $$CharactersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.characterId,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableFilterComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SegmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $SegmentsTable> {
  $$SegmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get paragraphIndex => $composableBuilder(
    column: $table.paragraphIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get audioStale => $composableBuilder(
    column: $table.audioStale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get renderedSpeed => $composableBuilder(
    column: $table.renderedSpeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dictionaryStale => $composableBuilder(
    column: $table.dictionaryStale,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CharactersTableOrderingComposer get characterId {
    final $$CharactersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.characterId,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableOrderingComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SegmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SegmentsTable> {
  $$SegmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get paragraphIndex => $composableBuilder(
    column: $table.paragraphIndex,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get audioStale => $composableBuilder(
    column: $table.audioStale,
    builder: (column) => column,
  );

  GeneratedColumn<int> get renderedSpeed => $composableBuilder(
    column: $table.renderedSpeed,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get dictionaryStale => $composableBuilder(
    column: $table.dictionaryStale,
    builder: (column) => column,
  );

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CharactersTableAnnotationComposer get characterId {
    final $$CharactersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.characterId,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableAnnotationComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SegmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SegmentsTable,
          Segment,
          $$SegmentsTableFilterComposer,
          $$SegmentsTableOrderingComposer,
          $$SegmentsTableAnnotationComposer,
          $$SegmentsTableCreateCompanionBuilder,
          $$SegmentsTableUpdateCompanionBuilder,
          (Segment, $$SegmentsTableReferences),
          Segment,
          PrefetchHooks Function({bool projectId, bool characterId})
        > {
  $$SegmentsTableTableManager(_$AppDatabase db, $SegmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SegmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SegmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SegmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> projectId = const Value.absent(),
                Value<int?> characterId = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> paragraphIndex = const Value.absent(),
                Value<bool> audioStale = const Value.absent(),
                Value<int?> renderedSpeed = const Value.absent(),
                Value<bool> dictionaryStale = const Value.absent(),
              }) => SegmentsCompanion(
                id: id,
                projectId: projectId,
                characterId: characterId,
                content: content,
                order: order,
                paragraphIndex: paragraphIndex,
                audioStale: audioStale,
                renderedSpeed: renderedSpeed,
                dictionaryStale: dictionaryStale,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int projectId,
                Value<int?> characterId = const Value.absent(),
                required String content,
                required int order,
                required int paragraphIndex,
                Value<bool> audioStale = const Value.absent(),
                Value<int?> renderedSpeed = const Value.absent(),
                Value<bool> dictionaryStale = const Value.absent(),
              }) => SegmentsCompanion.insert(
                id: id,
                projectId: projectId,
                characterId: characterId,
                content: content,
                order: order,
                paragraphIndex: paragraphIndex,
                audioStale: audioStale,
                renderedSpeed: renderedSpeed,
                dictionaryStale: dictionaryStale,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SegmentsTable, Segment>(table),
                  $$SegmentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectId = false, characterId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (projectId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.projectId,
                        referencedTable: $$SegmentsTableReferences
                            ._projectIdTable(db),
                        referencedColumn: $$SegmentsTableReferences
                            ._projectIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (characterId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.characterId,
                        referencedTable: $$SegmentsTableReferences
                            ._characterIdTable(db),
                        referencedColumn: $$SegmentsTableReferences
                            ._characterIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SegmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SegmentsTable,
      Segment,
      $$SegmentsTableFilterComposer,
      $$SegmentsTableOrderingComposer,
      $$SegmentsTableAnnotationComposer,
      $$SegmentsTableCreateCompanionBuilder,
      $$SegmentsTableUpdateCompanionBuilder,
      (Segment, $$SegmentsTableReferences),
      Segment,
      PrefetchHooks Function({bool projectId, bool characterId})
    >;
typedef $$AudioCacheTableCreateCompanionBuilder = AudioCacheCompanion Function({
  required String hash,
  required String filePath,
  required int durationMs,
  required String modelId,
  required DateTime createdAt,
  Value<List<String>> unknownWords,
  Value<int> rowid,
});
typedef $$AudioCacheTableUpdateCompanionBuilder = AudioCacheCompanion Function({
  Value<String> hash,
  Value<String> filePath,
  Value<int> durationMs,
  Value<String> modelId,
  Value<DateTime> createdAt,
  Value<List<String>> unknownWords,
  Value<int> rowid,
});

class $$AudioCacheTableFilterComposer
    extends Composer<_$AppDatabase, $AudioCacheTable> {
  $$AudioCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hash => $composableBuilder(
    column: $table.hash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<List<String>, List<String>, String>
  get unknownWords => $composableBuilder(
    column: $table.unknownWords,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );
}

class $$AudioCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $AudioCacheTable> {
  $$AudioCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hash => $composableBuilder(
    column: $table.hash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unknownWords => $composableBuilder(
    column: $table.unknownWords,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AudioCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $AudioCacheTable> {
  $$AudioCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<List<String>, String> get unknownWords =>
      $composableBuilder(
        column: $table.unknownWords,
        builder: (column) => column,
      );
}

class $$AudioCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AudioCacheTable,
          AudioCacheEntry,
          $$AudioCacheTableFilterComposer,
          $$AudioCacheTableOrderingComposer,
          $$AudioCacheTableAnnotationComposer,
          $$AudioCacheTableCreateCompanionBuilder,
          $$AudioCacheTableUpdateCompanionBuilder,
          (
            AudioCacheEntry,
            BaseReferences<_$AppDatabase, $AudioCacheTable, AudioCacheEntry>,
          ),
          AudioCacheEntry,
          PrefetchHooks Function()
        > {
  $$AudioCacheTableTableManager(_$AppDatabase db, $AudioCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AudioCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AudioCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AudioCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hash = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> modelId = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<List<String>> unknownWords = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AudioCacheCompanion(
                hash: hash,
                filePath: filePath,
                durationMs: durationMs,
                modelId: modelId,
                createdAt: createdAt,
                unknownWords: unknownWords,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hash,
                required String filePath,
                required int durationMs,
                required String modelId,
                required DateTime createdAt,
                Value<List<String>> unknownWords = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AudioCacheCompanion.insert(
                hash: hash,
                filePath: filePath,
                durationMs: durationMs,
                modelId: modelId,
                createdAt: createdAt,
                unknownWords: unknownWords,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AudioCacheTable, AudioCacheEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AudioCacheTable,
                    AudioCacheEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AudioCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AudioCacheTable,
      AudioCacheEntry,
      $$AudioCacheTableFilterComposer,
      $$AudioCacheTableOrderingComposer,
      $$AudioCacheTableAnnotationComposer,
      $$AudioCacheTableCreateCompanionBuilder,
      $$AudioCacheTableUpdateCompanionBuilder,
      (
        AudioCacheEntry,
        BaseReferences<_$AppDatabase, $AudioCacheTable, AudioCacheEntry>,
      ),
      AudioCacheEntry,
      PrefetchHooks Function()
    >;
typedef $$ExportsTableCreateCompanionBuilder = ExportsCompanion Function({
  Value<int> id,
  required int projectId,
  required ExportFormat format,
  required String filePath,
  required int size,
  required DateTime createdAt,
});
typedef $$ExportsTableUpdateCompanionBuilder = ExportsCompanion Function({
  Value<int> id,
  Value<int> projectId,
  Value<ExportFormat> format,
  Value<String> filePath,
  Value<int> size,
  Value<DateTime> createdAt,
});

final class $$ExportsTableReferences
    extends BaseReferences<_$AppDatabase, $ExportsTable, ExportRecord> {
  $$ExportsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjectsTable _projectIdTable(_$AppDatabase db) =>
      db.projects.createAlias('exports__project_id__projects__id');

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<int>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ExportsTableFilterComposer
    extends Composer<_$AppDatabase, $ExportsTable> {
  $$ExportsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ExportFormat, ExportFormat, String>
  get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExportsTableOrderingComposer
    extends Composer<_$AppDatabase, $ExportsTable> {
  $$ExportsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExportsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExportsTable> {
  $$ExportsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ExportFormat, String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ExportsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExportsTable,
          ExportRecord,
          $$ExportsTableFilterComposer,
          $$ExportsTableOrderingComposer,
          $$ExportsTableAnnotationComposer,
          $$ExportsTableCreateCompanionBuilder,
          $$ExportsTableUpdateCompanionBuilder,
          (ExportRecord, $$ExportsTableReferences),
          ExportRecord,
          PrefetchHooks Function({bool projectId})
        > {
  $$ExportsTableTableManager(_$AppDatabase db, $ExportsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExportsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExportsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExportsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> projectId = const Value.absent(),
                Value<ExportFormat> format = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => ExportsCompanion(
                id: id,
                projectId: projectId,
                format: format,
                filePath: filePath,
                size: size,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int projectId,
                required ExportFormat format,
                required String filePath,
                required int size,
                required DateTime createdAt,
              }) => ExportsCompanion.insert(
                id: id,
                projectId: projectId,
                format: format,
                filePath: filePath,
                size: size,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExportsTable, ExportRecord>(table),
                  $$ExportsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (projectId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.projectId,
                        referencedTable: $$ExportsTableReferences
                            ._projectIdTable(db),
                        referencedColumn: $$ExportsTableReferences
                            ._projectIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ExportsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExportsTable,
      ExportRecord,
      $$ExportsTableFilterComposer,
      $$ExportsTableOrderingComposer,
      $$ExportsTableAnnotationComposer,
      $$ExportsTableCreateCompanionBuilder,
      $$ExportsTableUpdateCompanionBuilder,
      (ExportRecord, $$ExportsTableReferences),
      ExportRecord,
      PrefetchHooks Function({bool projectId})
    >;
typedef $$PronunciationsTableCreateCompanionBuilder =
    PronunciationsCompanion Function({
      required String word,
      required String replacement,
      Value<bool> matchCase,
      Value<int> rowid,
    });
typedef $$PronunciationsTableUpdateCompanionBuilder =
    PronunciationsCompanion Function({
      Value<String> word,
      Value<String> replacement,
      Value<bool> matchCase,
      Value<int> rowid,
    });

class $$PronunciationsTableFilterComposer
    extends Composer<_$AppDatabase, $PronunciationsTable> {
  $$PronunciationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get word => $composableBuilder(
    column: $table.word,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get matchCase => $composableBuilder(
    column: $table.matchCase,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PronunciationsTableOrderingComposer
    extends Composer<_$AppDatabase, $PronunciationsTable> {
  $$PronunciationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get word => $composableBuilder(
    column: $table.word,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get matchCase => $composableBuilder(
    column: $table.matchCase,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PronunciationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PronunciationsTable> {
  $$PronunciationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get word =>
      $composableBuilder(column: $table.word, builder: (column) => column);

  GeneratedColumn<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get matchCase =>
      $composableBuilder(column: $table.matchCase, builder: (column) => column);
}

class $$PronunciationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PronunciationsTable,
          Pronunciation,
          $$PronunciationsTableFilterComposer,
          $$PronunciationsTableOrderingComposer,
          $$PronunciationsTableAnnotationComposer,
          $$PronunciationsTableCreateCompanionBuilder,
          $$PronunciationsTableUpdateCompanionBuilder,
          (
            Pronunciation,
            BaseReferences<_$AppDatabase, $PronunciationsTable, Pronunciation>,
          ),
          Pronunciation,
          PrefetchHooks Function()
        > {
  $$PronunciationsTableTableManager(
    _$AppDatabase db,
    $PronunciationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PronunciationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PronunciationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PronunciationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> word = const Value.absent(),
                Value<String> replacement = const Value.absent(),
                Value<bool> matchCase = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PronunciationsCompanion(
                word: word,
                replacement: replacement,
                matchCase: matchCase,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String word,
                required String replacement,
                Value<bool> matchCase = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PronunciationsCompanion.insert(
                word: word,
                replacement: replacement,
                matchCase: matchCase,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PronunciationsTable, Pronunciation>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PronunciationsTable,
                    Pronunciation
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PronunciationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PronunciationsTable,
      Pronunciation,
      $$PronunciationsTableFilterComposer,
      $$PronunciationsTableOrderingComposer,
      $$PronunciationsTableAnnotationComposer,
      $$PronunciationsTableCreateCompanionBuilder,
      $$PronunciationsTableUpdateCompanionBuilder,
      (
        Pronunciation,
        BaseReferences<_$AppDatabase, $PronunciationsTable, Pronunciation>,
      ),
      Pronunciation,
      PrefetchHooks Function()
    >;
typedef $$FavoriteVoicesTableCreateCompanionBuilder =
    FavoriteVoicesCompanion Function({
      required String voiceId,
      Value<int> rowid,
    });
typedef $$FavoriteVoicesTableUpdateCompanionBuilder =
    FavoriteVoicesCompanion Function({Value<String> voiceId, Value<int> rowid});

class $$FavoriteVoicesTableFilterComposer
    extends Composer<_$AppDatabase, $FavoriteVoicesTable> {
  $$FavoriteVoicesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get voiceId => $composableBuilder(
    column: $table.voiceId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoriteVoicesTableOrderingComposer
    extends Composer<_$AppDatabase, $FavoriteVoicesTable> {
  $$FavoriteVoicesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get voiceId => $composableBuilder(
    column: $table.voiceId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoriteVoicesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavoriteVoicesTable> {
  $$FavoriteVoicesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get voiceId =>
      $composableBuilder(column: $table.voiceId, builder: (column) => column);
}

class $$FavoriteVoicesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavoriteVoicesTable,
          FavoriteVoice,
          $$FavoriteVoicesTableFilterComposer,
          $$FavoriteVoicesTableOrderingComposer,
          $$FavoriteVoicesTableAnnotationComposer,
          $$FavoriteVoicesTableCreateCompanionBuilder,
          $$FavoriteVoicesTableUpdateCompanionBuilder,
          (
            FavoriteVoice,
            BaseReferences<_$AppDatabase, $FavoriteVoicesTable, FavoriteVoice>,
          ),
          FavoriteVoice,
          PrefetchHooks Function()
        > {
  $$FavoriteVoicesTableTableManager(
    _$AppDatabase db,
    $FavoriteVoicesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoriteVoicesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoriteVoicesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoriteVoicesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> voiceId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => FavoriteVoicesCompanion(voiceId: voiceId, rowid: rowid),
          createCompanionCallback: ({
            required String voiceId,
            Value<int> rowid = const Value.absent(),
          }) => FavoriteVoicesCompanion.insert(voiceId: voiceId, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FavoriteVoicesTable, FavoriteVoice>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $FavoriteVoicesTable,
                    FavoriteVoice
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavoriteVoicesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavoriteVoicesTable,
      FavoriteVoice,
      $$FavoriteVoicesTableFilterComposer,
      $$FavoriteVoicesTableOrderingComposer,
      $$FavoriteVoicesTableAnnotationComposer,
      $$FavoriteVoicesTableCreateCompanionBuilder,
      $$FavoriteVoicesTableUpdateCompanionBuilder,
      (
        FavoriteVoice,
        BaseReferences<_$AppDatabase, $FavoriteVoicesTable, FavoriteVoice>,
      ),
      FavoriteVoice,
      PrefetchHooks Function()
    >;
typedef $$TurnDraftsTableCreateCompanionBuilder = TurnDraftsCompanion Function({
  Value<int> projectId,
  Value<int?> characterId,
  required String content,
});
typedef $$TurnDraftsTableUpdateCompanionBuilder = TurnDraftsCompanion Function({
  Value<int> projectId,
  Value<int?> characterId,
  Value<String> content,
});

final class $$TurnDraftsTableReferences
    extends BaseReferences<_$AppDatabase, $TurnDraftsTable, TurnDraftRow> {
  $$TurnDraftsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProjectsTable _projectIdTable(_$AppDatabase db) =>
      db.projects.createAlias('turn_drafts__project_id__projects__id');

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<int>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CharactersTable _characterIdTable(_$AppDatabase db) =>
      db.characters.createAlias('turn_drafts__character_id__characters__id');

  $$CharactersTableProcessedTableManager? get characterId {
    final $_column = $_itemColumn<int>('character_id');
    if ($_column == null) return null;
    final manager = $$CharactersTableTableManager(
      $_db,
      $_db.characters,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_characterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TurnDraftsTableFilterComposer
    extends Composer<_$AppDatabase, $TurnDraftsTable> {
  $$TurnDraftsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CharactersTableFilterComposer get characterId {
    final $$CharactersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.characterId,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableFilterComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TurnDraftsTableOrderingComposer
    extends Composer<_$AppDatabase, $TurnDraftsTable> {
  $$TurnDraftsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CharactersTableOrderingComposer get characterId {
    final $$CharactersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.characterId,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableOrderingComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TurnDraftsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TurnDraftsTable> {
  $$TurnDraftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CharactersTableAnnotationComposer get characterId {
    final $$CharactersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.characterId,
      referencedTable: $db.characters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CharactersTableAnnotationComposer(
            $db: $db,
            $table: $db.characters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TurnDraftsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TurnDraftsTable,
          TurnDraftRow,
          $$TurnDraftsTableFilterComposer,
          $$TurnDraftsTableOrderingComposer,
          $$TurnDraftsTableAnnotationComposer,
          $$TurnDraftsTableCreateCompanionBuilder,
          $$TurnDraftsTableUpdateCompanionBuilder,
          (TurnDraftRow, $$TurnDraftsTableReferences),
          TurnDraftRow,
          PrefetchHooks Function({bool projectId, bool characterId})
        > {
  $$TurnDraftsTableTableManager(_$AppDatabase db, $TurnDraftsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TurnDraftsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TurnDraftsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TurnDraftsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> projectId = const Value.absent(),
                Value<int?> characterId = const Value.absent(),
                Value<String> content = const Value.absent(),
              }) => TurnDraftsCompanion(
                projectId: projectId,
                characterId: characterId,
                content: content,
              ),
          createCompanionCallback:
              ({
                Value<int> projectId = const Value.absent(),
                Value<int?> characterId = const Value.absent(),
                required String content,
              }) => TurnDraftsCompanion.insert(
                projectId: projectId,
                characterId: characterId,
                content: content,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TurnDraftsTable, TurnDraftRow>(table),
                  $$TurnDraftsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectId = false, characterId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (projectId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.projectId,
                        referencedTable: $$TurnDraftsTableReferences
                            ._projectIdTable(db),
                        referencedColumn: $$TurnDraftsTableReferences
                            ._projectIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (characterId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.characterId,
                        referencedTable: $$TurnDraftsTableReferences
                            ._characterIdTable(db),
                        referencedColumn: $$TurnDraftsTableReferences
                            ._characterIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$TurnDraftsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TurnDraftsTable,
      TurnDraftRow,
      $$TurnDraftsTableFilterComposer,
      $$TurnDraftsTableOrderingComposer,
      $$TurnDraftsTableAnnotationComposer,
      $$TurnDraftsTableCreateCompanionBuilder,
      $$TurnDraftsTableUpdateCompanionBuilder,
      (TurnDraftRow, $$TurnDraftsTableReferences),
      TurnDraftRow,
      PrefetchHooks Function({bool projectId, bool characterId})
    >;
typedef $$ProjectAudiosTableCreateCompanionBuilder =
    ProjectAudiosCompanion Function({
      Value<int> projectId,
      required String directory,
      required int durationMs,
      required String modelId,
      Value<bool> isStale,
      required DateTime createdAt,
      Value<int> positionMs,
      Value<String> settingsJson,
      Value<String> dictionaryJson,
      Value<String> staleAnnouncements,
    });
typedef $$ProjectAudiosTableUpdateCompanionBuilder =
    ProjectAudiosCompanion Function({
      Value<int> projectId,
      Value<String> directory,
      Value<int> durationMs,
      Value<String> modelId,
      Value<bool> isStale,
      Value<DateTime> createdAt,
      Value<int> positionMs,
      Value<String> settingsJson,
      Value<String> dictionaryJson,
      Value<String> staleAnnouncements,
    });

final class $$ProjectAudiosTableReferences
    extends
        BaseReferences<_$AppDatabase, $ProjectAudiosTable, ProjectAudioRow> {
  $$ProjectAudiosTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProjectsTable _projectIdTable(_$AppDatabase db) =>
      db.projects.createAlias('project_audios__project_id__projects__id');

  $$ProjectsTableProcessedTableManager get projectId {
    final $_column = $_itemColumn<int>('project_id')!;

    final manager = $$ProjectsTableTableManager(
      $_db,
      $_db.projects,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_projectIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ProjectAudiosTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectAudiosTable> {
  $$ProjectAudiosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get directory => $composableBuilder(
    column: $table.directory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isStale => $composableBuilder(
    column: $table.isStale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settingsJson => $composableBuilder(
    column: $table.settingsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dictionaryJson => $composableBuilder(
    column: $table.dictionaryJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get staleAnnouncements => $composableBuilder(
    column: $table.staleAnnouncements,
    builder: (column) => ColumnFilters(column),
  );

  $$ProjectsTableFilterComposer get projectId {
    final $$ProjectsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableFilterComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProjectAudiosTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectAudiosTable> {
  $$ProjectAudiosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get directory => $composableBuilder(
    column: $table.directory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isStale => $composableBuilder(
    column: $table.isStale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settingsJson => $composableBuilder(
    column: $table.settingsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dictionaryJson => $composableBuilder(
    column: $table.dictionaryJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get staleAnnouncements => $composableBuilder(
    column: $table.staleAnnouncements,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProjectsTableOrderingComposer get projectId {
    final $$ProjectsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableOrderingComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProjectAudiosTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectAudiosTable> {
  $$ProjectAudiosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get directory =>
      $composableBuilder(column: $table.directory, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<bool> get isStale =>
      $composableBuilder(column: $table.isStale, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get settingsJson => $composableBuilder(
    column: $table.settingsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dictionaryJson => $composableBuilder(
    column: $table.dictionaryJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get staleAnnouncements => $composableBuilder(
    column: $table.staleAnnouncements,
    builder: (column) => column,
  );

  $$ProjectsTableAnnotationComposer get projectId {
    final $$ProjectsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.projectId,
      referencedTable: $db.projects,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProjectsTableAnnotationComposer(
            $db: $db,
            $table: $db.projects,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProjectAudiosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectAudiosTable,
          ProjectAudioRow,
          $$ProjectAudiosTableFilterComposer,
          $$ProjectAudiosTableOrderingComposer,
          $$ProjectAudiosTableAnnotationComposer,
          $$ProjectAudiosTableCreateCompanionBuilder,
          $$ProjectAudiosTableUpdateCompanionBuilder,
          (ProjectAudioRow, $$ProjectAudiosTableReferences),
          ProjectAudioRow,
          PrefetchHooks Function({bool projectId})
        > {
  $$ProjectAudiosTableTableManager(_$AppDatabase db, $ProjectAudiosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectAudiosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectAudiosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectAudiosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> projectId = const Value.absent(),
                Value<String> directory = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> modelId = const Value.absent(),
                Value<bool> isStale = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<String> settingsJson = const Value.absent(),
                Value<String> dictionaryJson = const Value.absent(),
                Value<String> staleAnnouncements = const Value.absent(),
              }) => ProjectAudiosCompanion(
                projectId: projectId,
                directory: directory,
                durationMs: durationMs,
                modelId: modelId,
                isStale: isStale,
                createdAt: createdAt,
                positionMs: positionMs,
                settingsJson: settingsJson,
                dictionaryJson: dictionaryJson,
                staleAnnouncements: staleAnnouncements,
              ),
          createCompanionCallback:
              ({
                Value<int> projectId = const Value.absent(),
                required String directory,
                required int durationMs,
                required String modelId,
                Value<bool> isStale = const Value.absent(),
                required DateTime createdAt,
                Value<int> positionMs = const Value.absent(),
                Value<String> settingsJson = const Value.absent(),
                Value<String> dictionaryJson = const Value.absent(),
                Value<String> staleAnnouncements = const Value.absent(),
              }) => ProjectAudiosCompanion.insert(
                projectId: projectId,
                directory: directory,
                durationMs: durationMs,
                modelId: modelId,
                isStale: isStale,
                createdAt: createdAt,
                positionMs: positionMs,
                settingsJson: settingsJson,
                dictionaryJson: dictionaryJson,
                staleAnnouncements: staleAnnouncements,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProjectAudiosTable, ProjectAudioRow>(table),
                  $$ProjectAudiosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({projectId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (projectId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.projectId,
                        referencedTable: $$ProjectAudiosTableReferences
                            ._projectIdTable(db),
                        referencedColumn: $$ProjectAudiosTableReferences
                            ._projectIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ProjectAudiosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectAudiosTable,
      ProjectAudioRow,
      $$ProjectAudiosTableFilterComposer,
      $$ProjectAudiosTableOrderingComposer,
      $$ProjectAudiosTableAnnotationComposer,
      $$ProjectAudiosTableCreateCompanionBuilder,
      $$ProjectAudiosTableUpdateCompanionBuilder,
      (ProjectAudioRow, $$ProjectAudiosTableReferences),
      ProjectAudioRow,
      PrefetchHooks Function({bool projectId})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSettingRow,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingRow,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingRow>,
          ),
          AppSettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppSettingsTable,
                    AppSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSettingRow,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingRow,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingRow>,
      ),
      AppSettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db, _db.projects);
  $$CharactersTableTableManager get characters =>
      $$CharactersTableTableManager(_db, _db.characters);
  $$SegmentsTableTableManager get segments =>
      $$SegmentsTableTableManager(_db, _db.segments);
  $$AudioCacheTableTableManager get audioCache =>
      $$AudioCacheTableTableManager(_db, _db.audioCache);
  $$ExportsTableTableManager get exports =>
      $$ExportsTableTableManager(_db, _db.exports);
  $$PronunciationsTableTableManager get pronunciations =>
      $$PronunciationsTableTableManager(_db, _db.pronunciations);
  $$FavoriteVoicesTableTableManager get favoriteVoices =>
      $$FavoriteVoicesTableTableManager(_db, _db.favoriteVoices);
  $$TurnDraftsTableTableManager get turnDrafts =>
      $$TurnDraftsTableTableManager(_db, _db.turnDrafts);
  $$ProjectAudiosTableTableManager get projectAudios =>
      $$ProjectAudiosTableTableManager(_db, _db.projectAudios);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
