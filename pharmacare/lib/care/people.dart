part of 'care.dart';

extension People on _Care {
  Widget avatar(double radius) {
    final path = prefs.getString('care.avatar.$uid');
    final ok = path != null && File(path).existsSync();
    return CircleAvatar(
        backgroundColor: colors.primaryContainer,
        radius: radius,
        backgroundImage: ok ? FileImage(File(path)) : null,
        child: ok
            ? null
            : bold(
                user.trim().isEmpty
                    ? 'P'
                    : user.trim().characters.first.toUpperCase(),
                radius * .82,
                colors.primary));
  }

  Future<void> editMe() async {
    final text = TextEditingController(text: user);
    bool changed = false;
    await sheet<void>(
        context,
        lang('Profilini düzenle', 'Edit your profile'),
        (c, u) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: avatar(44)),
              gap,
              Wrap(alignment: WrapAlignment.center, children: [
                TextButton(
                    onPressed: () async {
                      try {
                        final x = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 700,
                            imageQuality: 85);
                        if (x == null) return;
                        final f = await File(x.path).copy(
                            '${(await folder("profile")).path}/avatar-${DateTime.now().millisecondsSinceEpoch}.jpg');
                        await prefs.setString('care.avatar.$uid', f.path);
                        edit(() {});
                        if (c.mounted) u(() {});
                      } catch (_) {
                        say('Fotoğraf açılamadı.');
                      }
                    },
                    child: Text(lang('Fotoğraf seç', 'Choose photo'))),
                TextButton(
                    onPressed: () async {
                      await prefs.remove('care.avatar.$uid');
                      if (c.mounted) u(() {});
                      edit(() {});
                    },
                    child: Text(lang('Kaldır', 'Remove')))
              ]),
              gap,
              field(text, lang('Görünen ad', 'Display name')),
              FilledButton(
                  onPressed: () {
                    if (text.text.trim().isNotEmpty) {
                      changed = true;
                      Navigator.pop(c);
                    }
                  },
                  child: Text(lang('Adı kaydet', 'Save name')))
            ]));
    if (changed && mounted)
      await run(() async {
        await context.read<AuthProvider>().rename(text.text.trim());
        user = text.text.trim();
      });
  }

  Future<void> addPerson([RowData? m]) async {
    final name = TextEditingController(text: m?['name']),
        relation = TextEditingController(text: m?['relation']);
    final save = await sheet<bool>(
        context,
        lang('Aile profili', 'Family profile'),
        (c, u) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              field(name, lang('Ad', 'Name')),
              field(relation, 'Yakınlık'),
              note(
                  'Bu profil kendi hesabında tutulur. Uzaktan erişim ayrı bir davet gerektirir.'),
              gap,
              FilledButton(
                  onPressed: () {
                    if (name.text.trim().isNotEmpty) Navigator.pop(c, true);
                  },
                  child: Text(lang('Kaydet', 'Save')))
            ]));
    if (save != true) return;
    final data = {'name': name.text.trim(), 'relation': relation.text.trim()};
    await run(() => m == null
        ? api.post('/family', data: data)
        : api.put("/family/${m['id']}", data: data));
  }

  Future<void> invite() async {
    if (!await confirm(context, '$person için davet oluştur?',
        'Davet kodu 15 dakika ve tek kullanım için geçerli. Paylaşımdan önce kişinin iznini al. Bağlantıyı ayrıca onaylaman gerekir.',
        label: lang('Kod oluştur', 'Create code'))) return;
    final deadline = DateTime.now().add(const Duration(minutes: 15));
    String? code;
    final ok = await run(() async {
      code = (await api.post('/care/invite', data: {'profile': profile}))
          .data['code'];
    });
    if (ok && mounted)
      await sheet<void>(
          context,
          lang('Davet kodu', 'Invite code'),
          (c, u) => Column(children: [
                StreamBuilder<int>(
                    stream:
                        Stream.periodic(const Duration(seconds: 1), (i) => i),
                    builder: (context, _) {
                      final seconds =
                          deadline.difference(DateTime.now()).inSeconds;
                      return bold(seconds <= 0
                          ? lang('Süre doldu', 'Expired')
                          : "${lang('Onay için kalan süre', 'Time to approve')} · ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}");
                    }),
                gap,
                SelectableText(code!,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 22)),
                gap,
                note(
                    'Kodu yalnızca güvendiğin kişiye ilet. İsteği süre dolmadan Aile sekmesinden onayla. Yeni kod önceki kullanılmamış kodu iptal eder.'),
                gap,
                FilledButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code!));
                      Navigator.pop(c);
                    },
                    icon: const Icon(Icons.copy),
                    label: Text(lang('Kopyala', 'Copy')))
              ]));
  }

  Future<void> join() async {
    final code = TextEditingController();
    final ok = await sheet<bool>(
        context,
        'Bir profile bağlan',
        (c, u) => Column(children: [
              field(code, '16 karakterli davet kodu'),
              note(
                  'İsteğini onaylayacak kişi hesabındaki ad ve e-posta adresini görebilir.'),
              gap,
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(lang('İstek gönder', 'Send request')))
            ]));
    if (ok != true) return;
    final value = code.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    if (!RegExp(r'^[0-9A-F]{16}$').hasMatch(value)) {
      say(lang('16 karakterli davet kodunu kontrol et.',
          'Check your 16-character code.'));
      return;
    }
    await run(() => api.post('/care/join', data: {'code': value}),
        message: lang('İstek gönderildi. Profil sahibinin onayı gerekiyor.',
            'Request sent. Waiting for approval.'));
  }

  Widget linkRow(RowData l) {
    final owner = l['ownerId'] == uid, active = l['approved'] == true;
    final left = DateTime.parse(l['expires']).difference(now).inSeconds;
    final member = l['family']?['name'] ??
        (owner ? lang('Kendim', 'Me') : l['owner']['name']);
    final title = owner ? (l['viewer']?['name'] ?? 'Kod oluşturuldu') : member;
    final path = "/care/links/${l['id']}";
    return panel(
        _rose,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(
                active
                    ? Icons.verified_user_outlined
                    : Icons.hourglass_top_rounded,
                color: active ? _jade : _rose),
            const SizedBox(width: 10),
            Expanded(
                child: bold(!owner && !active
                    ? lang('Gönderilen istek', 'Sent request')
                    : title))
          ]),
          if (!active)
            note(left <= 0
                ? lang('Süre doldu', 'Expired')
                : lang('Onay süresi · ${(left / 60).ceil()} dk kaldı',
                    'Approval · ${(left / 60).ceil()} min left')),
          if (active)
            note(owner
                ? lang('Paylaştığım profil · Salt okunur',
                    'Shared by me · Read only')
                : lang('Bana açılan profil', 'Shared with me')),
          if (owner || active)
            note(owner
                ? "$member · ${l['viewer']?['email'] ?? (DateTime.parse(l['expires']).isBefore(now) ? 'Kod süresi doldu' : 'Kod beklemede')}"
                : "${l['owner']['name']} • ${active ? lang('Salt okunur', 'Read only') : lang('Onay bekliyor', 'Awaiting approval')}"),
          if (owner && l['viewerId'] != null && !active && left > 0)
            FilledButton(
                onPressed: () async {
                  if (await confirm(context, '$member profilini paylaş?',
                      "${l['viewer']['email']} bu profilin ilaçlarını, stok durumunu, saatlerini ve tüm doz geçmişini okuyabilecek. Karşı tarafın kimliğini doğrula.",
                      label: 'Erişime izin ver'))
                    await run(() => api.patch(path, data: {'alerts': false}));
                },
                child: Text(lang('İsteği incele', 'Review request'))),
          if (owner && active)
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(lang('Kayıt bildirimleri', 'Record notifications')),
                subtitle: note(own?['mail'] == true
                    ? 'Alındı veya atlandı kaydında genel e-posta gönderilir.'
                    : 'E-posta için SMTP kurulumu gerekli.'),
                value: l['alerts'],
                onChanged: own?['mail'] != true && !l['alerts']
                    ? null
                    : (v) async {
                        if (v &&
                            !await confirm(context, 'E-posta izni ver?',
                                "${l['viewer']['email']} adresini doğrula. Her yeni kayıtta ilaç adı içermeyen bir bildirim alacak."))
                          return;
                        await run(() => api.patch(path, data: {'alerts': v}));
                      }),
          Wrap(children: [
            if (!owner && active)
              FilledButton(
                  onPressed: () => changeProfile(0, l['id']),
                  child: Text(lang('Planı gör', 'View schedule'))),
            TextButton(
                onPressed: () async {
                  if (await confirm(context, 'Bağlantı kaldırılsın mı?',
                      'Sonraki erişimler engellenir.'))
                    await run(() => api.delete(path));
                },
                child: Text(active
                    ? lang('Paylaşımı sonlandır', 'End sharing')
                    : 'İptal et'))
          ])
        ]));
  }

  List<Widget> family() => [
        section(lang('Profiller', 'Profiles'), lang('+ Ekle', '+ Add'),
            () => addPerson()),
        for (final p in people.entries)
          panel(
              _rose,
              ListTile(
                  leading: tile(context, Icons.person_outline),
                  title: Text(p.key == 0 ? user : p.value),
                  subtitle: Text(p.key == 0
                      ? lang('Kendim', 'Me')
                      : rows(own?['members'])
                          .firstWhere((m) => m['id'] == p.key)['relation']),
                  onTap: () => changeProfile(p.key, 0),
                  trailing: p.key == 0
                      ? null
                      : PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') {
                              await addPerson(rows(own?['members'])
                                  .firstWhere((m) => m['id'] == p.key));
                            } else if (await confirm(context, 'Profili sil?',
                                'İlaç bağlıysa önce ilaçları kaldırman gerekir.'))
                              await run(() => api.delete('/family/${p.key}'));
                          },
                          itemBuilder: (_) => [
                                PopupMenuItem(
                                    value: 'edit',
                                    child: Text(lang('Düzenle', 'Edit'))),
                                PopupMenuItem(
                                    value: 'delete',
                                    child: Text(lang('Sil', 'Delete')))
                              ])),
              padding: 3),
        section(lang('Bakım verenler', 'Caregivers')),
        panel(
            _rose,
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              note(
                  'Önce üstten paylaşılacak profili seç. Daveti kabul eden hesap, sen onaylayana kadar kayıt göremez.'),
              gap,
              if (link == 0)
                FilledButton.icon(
                    onPressed: offline ? null : invite,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: Text('$person için davet oluştur')),
              gap,
              OutlinedButton(
                  onPressed: offline ? null : join,
                  child: Text(lang('Davet kodu gir', 'Enter invite code')))
            ])),
        if (offline)
          note(lang('Paylaşım yönetimi için sunucuya bağlan.',
              'Connect to manage sharing.')),
        if (links.any((l) => l['approved'] != true))
          section(lang('Bekleyen davetler', 'Pending invitations')),
        ...links.where((l) => l['approved'] != true).map(linkRow),
        if (links.any((l) => l['approved'] == true))
          section(lang('Etkin paylaşımlar', 'Active shares')),
        ...links.where((l) => l['approved'] == true).map(linkRow)
      ];
  List<Widget> profilePage() => [
        Center(child: GestureDetector(onTap: editMe, child: avatar(49))),
        gap,
        panel(
            _jade,
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: bold(user),
                subtitle: note(lang('Profili düzenle', 'Edit profile')),
                onTap: editMe,
                trailing: const Icon(Icons.edit_outlined))),
        section(lang('Görünüm', 'Appearance')),
        panel(
            _iris,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, children: [
                for (int i = 0; i < 3; i++)
                  ChoiceChip(
                      label: Text([
                        lang('Sistem', 'System'),
                        lang('Açık', 'Light'),
                        lang('Koyu', 'Dark')
                      ][i]),
                      selected: (prefs.getInt('care.theme') ?? 0) == i,
                      onSelected: (_) async {
                        await prefs.setInt('care.theme', i);
                        settings.value++;
                        edit(() {});
                      })
              ]),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(lang('Basit görünüm', 'Simple mode')),
                  subtitle: note(lang(
                      'Büyük metin, sade gezinme ve daha az hareket',
                      'Larger text, simple navigation and less motion')),
                  value: simple,
                  onChanged: (v) async {
                    await prefs.setBool('care.simple', v);
                    settings.value++;
                    edit(() {});
                  }),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(lang('Animasyonlar', 'Animations')),
                  value: motion,
                  onChanged: simple
                      ? null
                      : (v) async {
                          await prefs.setBool('care.still', !v);
                          settings.value++;
                          edit(() {});
                        })
            ])),
        panel(
            _sky,
            Column(children: [
              SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Türkçe')),
                    ButtonSegment(value: true, label: Text('English'))
                  ],
                  selected: {
                    english
                  },
                  onSelectionChanged: (v) async {
                    await prefs.setBool('pc.en', v.first);
                    settings.value++;
                    edit(() {});
                    await refresh();
                  }),
              gap,
              bold(lang('Yazı boyutu', 'Font size')),
              Slider(
                  min: 1,
                  max: 1.5,
                  divisions: 5,
                  label:
                      '%${((prefs.getDouble("pc.scale") ?? 1) * 100).round()}',
                  value: prefs.getDouble('pc.scale') ?? 1,
                  onChanged: (v) {
                    prefs.setDouble('pc.scale', v);
                    settings.value++;
                    edit(() {});
                  }),
              if (Platform.isIOS)
                SwitchListTile(
                    title: Text(lang(
                        'Ana ekran widget paylaşımı', 'Home screen widget')),
                    subtitle: note(lang(
                        'Kişisel planın yalnızca günlük sayılarını paylaşır. Widget eklentisi gerekir.',
                        'Shares counts only. Requires the widget extension.')),
                    value: prefs.getBool('widget.$uid') ?? false,
                    onChanged: (v) async {
                      await prefs.setBool('widget.$uid', v);
                      edit(() {});
                      await updateWidget();
                    }),
              if (Platform.isIOS)
                TextButton.icon(
                    onPressed: widgetHelp,
                    icon: const Icon(Icons.widgets_outlined),
                    label: Text(lang('Widget kurulumu ve durum',
                        'Widget setup and status'))),
              note('PharmaCare 2.2.0 • 4')
            ])),
        section(lang('Hatırlatmalar', 'Reminders')),
        panel(
            _jade,
            Column(children: [
              SwitchListTile(
                  title: Text(lang(
                      'Bildirimler ve alarmlar', 'Notifications and alarms')),
                  subtitle: note(lang(
                      'Alarmı Dolap → ilaç ayrıntısı bölümünde her saat için ayrı açabilirsin.',
                      'Enable alarms for individual times in your cabinet.')),
                  value: prefs.getBool('all_notifications_enabled') ?? true,
                  onChanged: (v) async {
                    if (v && !await permissions()) {
                      say('Telefonun bildirim ayarlarını kontrol et.');
                      return;
                    }
                    await prefs.setBool('all_notifications_enabled', v);
                    if (!v) {
                      await clearDoseAlarms();
                      await alerts.cancelAll();
                    }
                    await refresh();
                  }),
              SwitchListTile(
                  title:
                      Text(lang('Normal bildirim sesi', 'Notification sound')),
                  value: prefs.getBool('vibration_enabled') ?? true,
                  onChanged: (v) async {
                    await prefs.setBool('vibration_enabled', v);
                    await alerts.cancelAll();
                    await refresh();
                  }),
              ListTile(
                  title: DropdownButton<String>(
                      isExpanded: true,
                      value: prefs.getString('pc.sound') ?? 'system',
                      items: [
                        for (final e in {
                          'system': lang('Sistem sesi', 'System sound'),
                          'chime': lang('Çan', 'Chime'),
                          'bloom': lang('Melodi', 'Melody')
                        }.entries)
                          DropdownMenuItem(value: e.key, child: Text(e.value))
                      ],
                      onChanged: (v) async {
                        await prefs.setString('pc.sound', v!);
                        edit(() {});
                        await refresh();
                      })),
              ListTile(
                  leading: const Icon(Icons.notifications_active),
                  title: Text(lang('Bildirim testi', 'Test notification')),
                  onTap: () async {
                    try {
                      if (!await permissions()) {
                        say('Bildirim izni gerekiyor.');
                        return;
                      }
                      await testSound();
                      say(lang('5 saniye sonra • Telefonu kilitle.',
                          'Lock your phone for 5 seconds.'));
                    } catch (_) {
                      say('Test başlatılamadı.');
                    }
                  }),
              SwitchListTile(
                  title: Text(lang(
                      'Her sabah 09.00 kontrolü', 'Daily check-in at 09:00')),
                  subtitle: note(lang(
                      'Planını açmayı hatırlatır. Doz bildirimi değildir.',
                      'A recurring check-in, independent of your doses.')),
                  value: prefs.getBool('pc.review') ?? false,
                  onChanged: (v) async {
                    await prefs.setBool('pc.review', v);
                    edit(() {});
                    await refresh();
                  }),
              ListTile(
                  title: Text(lang('İzinleri kontrol et', 'Check permissions')),
                  subtitle: note(
                      'Telefon en yakın 60 uyarıyı saklar. Planı yenilemek için uygulamayı düzenli aç.'),
                  onTap: () async {
                    say(await permissions()
                        ? 'Bildirim izni açık.'
                        : 'Sistem ayarlarından bildirimlere izin ver.');
                    await refresh();
                  })
            ]),
            padding: 2),
        panel(
            _jade,
            Column(children: [
              ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(lang('İlaç rehberi ve sesli okuma',
                      'Medicine guide and audio')),
                  onTap: guide),
              ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title:
                      Text(lang('Gizlilik ve güvenlik', 'Privacy & security')),
                  onTap: () async {
                    final r = await context.push<String>('/privacy-settings');
                    if (mounted && r == 'report') edit(() => index = 2);
                  }),
              ListTile(
                  leading: const Icon(Icons.key),
                  title: Text(lang('Şifre değiştir', 'Change password')),
                  onTap: () => context.push('/change-password')),
              ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(lang('Oturumu kapat', 'Sign out')),
                  onTap: signOut)
            ]),
            padding: 0)
      ];
}
