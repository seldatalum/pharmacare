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
        'Profilini düzenle',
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
                    child: const Text('Fotoğraf seç')),
                TextButton(
                    onPressed: () async {
                      await prefs.remove('care.avatar.$uid');
                      if (c.mounted) u(() {});
                      edit(() {});
                    },
                    child: const Text('Kaldır'))
              ]),
              gap,
              field(text, 'Görünen ad'),
              FilledButton(
                  onPressed: () {
                    if (text.text.trim().isNotEmpty) {
                      changed = true;
                      Navigator.pop(c);
                    }
                  },
                  child: const Text('Adı kaydet'))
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
        'Aile profili',
        (c, u) =>
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              field(name, 'Ad'),
              field(relation, 'Yakınlık'),
              note(
                  'Bu profil kendi hesabında tutulur. Uzaktan erişim ayrı bir davet gerektirir.'),
              gap,
              FilledButton(
                  onPressed: () {
                    if (name.text.trim().isNotEmpty) Navigator.pop(c, true);
                  },
                  child: const Text('Kaydet'))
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
        label: 'Kod oluştur')) return;
    String? code;
    final ok = await run(() async {
      code = (await api.post('/care/invite', data: {'profile': profile}))
          .data['code'];
    });
    if (ok && mounted)
      await sheet<void>(
          context,
          'Davet kodu',
          (c, u) => Column(children: [
                SelectableText(code!,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 22)),
                gap,
                note(
                    'Kodu yalnızca güvendiğin kişiye ilet. Kişi katıldıktan sonra Aile sekmesinden kimliğini doğrula.'),
                gap,
                FilledButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code!));
                      Navigator.pop(c);
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Kopyala'))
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
                  child: const Text('İstek gönder'))
            ]));
    if (ok == true)
      await run(() => api.post('/care/join', data: {'code': code.text.trim()}),
          message: 'İstek gönderildi. Profil sahibinin onayı gerekiyor.');
  }

  Widget linkRow(RowData l) {
    final owner = l['ownerId'] == uid, active = l['approved'] == true;
    final member =
        l['family']?['name'] ?? (owner ? 'Kendim' : l['owner']['name']);
    final title = owner ? (l['viewer']?['name'] ?? 'Kod oluşturuldu') : member;
    final path = "/care/links/${l['id']}";
    return panel(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      bold(title),
      note(owner
          ? "$member · ${l['viewer']?['email'] ?? (DateTime.parse(l['expires']).isBefore(now) ? 'Kod süresi doldu' : 'Kod beklemede')}"
          : "${l['owner']['name']} • ${active ? 'Salt okunur' : 'Onay bekliyor'}"),
      if (owner && l['viewerId'] != null && !active)
        FilledButton(
            onPressed: () async {
              if (await confirm(context, '$member profilini paylaş?',
                  "${l['viewer']['email']} bu profilin ilaçlarını, stok durumunu, saatlerini ve tüm doz geçmişini okuyabilecek. Karşı tarafın kimliğini doğrula.",
                  label: 'Erişime izin ver'))
                await run(() => api.patch(path, data: {'alerts': false}));
            },
            child: const Text('İsteği incele')),
      if (owner && active)
        SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kayıt bildirimleri'),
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
              child: const Text('Planı gör')),
        TextButton(
            onPressed: () async {
              if (await confirm(context, 'Bağlantı kaldırılsın mı?',
                  'Sonraki erişimler engellenir.'))
                await run(() => api.delete(path));
            },
            child: Text(active ? 'Paylaşımı sonlandır' : 'İptal et'))
      ])
    ]));
  }

  List<Widget> family() => [
        section('Profiller', '+ Ekle', () => addPerson()),
        for (final p in people.entries)
          panel(
              ListTile(
                  leading: tile(context, Icons.person_outline),
                  title: Text(p.key == 0 ? user : p.value),
                  subtitle: Text(p.key == 0
                      ? 'Kendim'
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
                          itemBuilder: (_) => const [
                                PopupMenuItem(
                                    value: 'edit', child: Text('Düzenle')),
                                PopupMenuItem(
                                    value: 'delete', child: Text('Sil'))
                              ])),
              padding: 3),
        section('Bakım verenler'),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          note(
              'Önce üstten paylaşılacak profili seç. Daveti kabul eden hesap, sen onaylayana kadar kayıt göremez.'),
          gap,
          if (link == 0)
            FilledButton.icon(
                onPressed: invite,
                icon: const Icon(Icons.person_add_alt_1),
                label: Text('$person için davet oluştur')),
          gap,
          OutlinedButton(onPressed: join, child: const Text('Davet kodu gir'))
        ])),
        ...links.map(linkRow)
      ];
  List<Widget> profilePage() => [
        panel(ListTile(
            contentPadding: EdgeInsets.zero,
            leading: avatar(26),
            title: bold(user),
            subtitle: note('Profili düzenle'),
            onTap: editMe,
            trailing: const Icon(Icons.edit_outlined))),
        section('Görünüm'),
        panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 6, children: [
            for (int i = 0; i < 3; i++)
              ChoiceChip(
                  label: Text(['Sistem', 'Açık', 'Koyu'][i]),
                  selected: (prefs.getInt('care.theme') ?? 0) == i,
                  onSelected: (_) async {
                    await prefs.setInt('care.theme', i);
                    settings.value++;
                    edit(() {});
                  })
          ]),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Basit görünüm'),
              subtitle: note('Büyük metin, sade gezinme ve daha az hareket'),
              value: simple,
              onChanged: (v) async {
                await prefs.setBool('care.simple', v);
                settings.value++;
                edit(() {});
              }),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Animasyonlar'),
              value: motion,
              onChanged: simple
                  ? null
                  : (v) async {
                      await prefs.setBool('care.still', !v);
                      settings.value++;
                      edit(() {});
                    })
        ])),
        section('Hatırlatmalar'),
        panel(
            Column(children: [
              SwitchListTile(
                  title: const Text('Yerel bildirimler'),
                  value: prefs.getBool('all_notifications_enabled') ?? true,
                  onChanged: (v) async {
                    if (v && !await permissions()) {
                      say('Telefonun bildirim ayarlarını kontrol et.');
                      return;
                    }
                    await prefs.setBool('all_notifications_enabled', v);
                    await refresh();
                  }),
              SwitchListTile(
                  title: const Text('Bildirim sesi'),
                  value: prefs.getBool('vibration_enabled') ?? true,
                  onChanged: (v) async {
                    await prefs.setBool('vibration_enabled', v);
                    await alerts.cancelAll();
                    await refresh();
                  }),
              ListTile(
                  title: const Text('İzinleri kontrol et'),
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
            Column(children: [
              ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('İlaç rehberi ve sesli okuma'),
                  onTap: guide),
              ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Gizlilik ve güvenlik'),
                  onTap: () async {
                    final r = await context.push<String>('/privacy-settings');
                    if (mounted && r == 'report') edit(() => index = 2);
                  }),
              ListTile(
                  leading: const Icon(Icons.key),
                  title: const Text('Şifre değiştir'),
                  onTap: () => context.push('/change-password')),
              ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Oturumu kapat'),
                  onTap: () => context.read<AuthProvider>().logout())
            ]),
            padding: 0)
      ];
}
