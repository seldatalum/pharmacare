part of 'care.dart';

String displayName(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return '—';
  return (text.startsWith('i') ? 'İ' : text.characters.first.toUpperCase()) +
      text.characters.skip(1).toString();
}

String defaultUnit(String? form) => switch (form) {
      'Tablet' => 'tablet',
      'Kapsül' => 'kapsül',
      'Şurup' => 'ml',
      'Sprey' => 'püskürtme',
      'Damla' => 'damla',
      'Krem' || 'Jel' || 'Merhem' => 'g',
      _ => 'birim'
    };
const stockUnits = [
  'birim',
  'tablet',
  'kapsül',
  'ml',
  'püskürtme',
  'damla',
  'g',
  'tüp',
  'kutu',
  'ampul'
];
const widgetChannel = MethodChannel('pharmacare/widget');

extension Extras on _Care {
  String unit(RowData m) => link == 0
      ? prefs.getString('pc.unit.$uid.${m["id"]}') ?? 'birim'
      : 'birim';
  Future<void> widgetHelp() async {
    String state = 'unknown';
    try {
      state = await widgetChannel.invokeMethod<String>('status') ?? state;
    } catch (_) {}
    if (!mounted) return;
    final ready = state == 'ready';
    await sheet<void>(
        context,
        lang('Ana ekran widget’ı', 'Home Screen widget'),
        (c, u) =>
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              bold(ready
                  ? lang('Paylaşım altyapısı hazır', 'Sharing is ready')
                  : state == 'missing'
                      ? lang(
                          'Widget eklentisi kurulu değil', 'Extension missing')
                      : state == 'group'
                          ? lang('Ortak App Group bulunamadı',
                              'Shared App Group missing')
                          : lang('Durum okunamadı', 'Status unavailable')),
              gap,
              note(ready
                  ? lang(
                      'Paylaşımı aç. iPhone ana ekranına basılı tutup Düzenle → Widget Ekle → PharmaCare seç. Yalnızca kendi günlük sayılarının son özeti görünür.',
                      'Enable sharing, then long press the Home Screen → Edit → Add Widget → PharmaCare. Only your latest personal daily counts appear.')
                  : lang(
                      'Mac’te Widget.sh çalıştır. Runner ve PharmaWidget için aynı App Group ile imzala ve uygulamayı yeniden yükle.',
                      'Run Widget.sh on Mac. Sign Runner and PharmaWidget with the same App Group and reinstall.'))
            ]));
  }

  Future<void> updateWidget() async {
    if (!Platform.isIOS) return;
    try {
      final list = timeline(
          rows(own?['meds']).where((m) => m['profile'] == 0).toList(),
          now,
          now);
      final configured = await widgetChannel.invokeMethod<bool>('update', {
        'day': day(now),
        'total': list.length,
        'taken': list.where((e) => e.state == 'taken').length,
        'visible': prefs.getBool('widget.$uid') ?? false,
        'en': english
      });
      if (configured != true && prefs.getBool('widget.$uid') == true) {
        await prefs.setBool('widget.$uid', false);
        edit(() {});
        if (mounted) await widgetHelp();
      }
    } catch (_) {}
  }

  Future<void> assistant() async {
    final choice = await Navigator.of(context).push<int>(MaterialPageRoute(
        builder: (c) => Scaffold(
            appBar: AppBar(
                title:
                    Text(lang('PharmaCare Asistan', 'PharmaCare Assistant'))),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              note('Seçili profil • $person'),
              gap,
              for (final item in [
                if (link == 0)
                  (
                    0,
                    Icons.document_scanner_outlined,
                    lang('İlaç kutusunu tara', 'Scan medicine box'),
                    lang('Kamera ile metni oku ve doğrula',
                        'Read and verify the label'),
                    _sky
                  ),
                (
                  1,
                  Icons.description_outlined,
                  lang('Prospektüsü sadeleştir', 'Simplify leaflet'),
                  lang('Yalnızca onayladığın metni gönder',
                      'Send only the text you approve'),
                  _iris
                ),
                (
                  2,
                  Icons.record_voice_over_outlined,
                  lang('Sesli dinle', 'Listen'),
                  lang('Etken maddeyi seçip dinle',
                      'Choose an ingredient and listen'),
                  _jade
                ),
                (
                  3,
                  Icons.question_answer_outlined,
                  lang('İlaç hakkında soru sor', 'Ask about a medicine'),
                  lang('Kaynaklı bilgi kartları', 'Fact cards with sources'),
                  _amber
                ),
                if (link == 0)
                  (
                    4,
                    Icons.alarm_add,
                    lang('Hatırlatıcı oluştur', 'Create reminder'),
                    lang('Yazarak veya saat seçerek planla',
                        'Type a plan or select times'),
                    _rose
                  ),
                (
                  5,
                  Icons.insights,
                  lang('Geçmişimi özetle', 'Summarize my history'),
                  lang('Son 7 günün kayıtlarını incele',
                      'Review the last seven days'),
                  _indigo
                )
              ])
                panel(
                    item.$5,
                    ListTile(
                        leading: tile(c, item.$2, item.$5),
                        title: bold(item.$3),
                        subtitle: note(item.$4),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(c, item.$1)),
                    padding: 4),
              note(lang('Asistan doz, tedavi veya etkileşim kararı vermez.',
                  'The assistant cannot make dose, treatment or interaction decisions.'))
            ]))));
    if (!mounted || choice == null) return;
    if (choice == 0) {
      final text = await recognize(context);
      if (text != null && mounted && link == 0) await medicine(null, text);
    } else if (choice == 4) {
      if (link == 0) await plan();
    } else if (choice == 5) {
      edit(() {
        reportMedicine = null;
        from = shift(now, -6);
        until = midnight(now);
        index = 2;
      });
    } else {
      await guide(choice);
    }
  }

  Future<void> removeMedicine(RowData m) async {
    if (link != 0 || offline || waitingCount > 0) {
      say('Önce bekleyen kayıtları eşitle.');
      return;
    }
    if (await confirm(context, 'İlacı sil?',
        'İlaç, planlar, geçmiş ve cihazdaki ekler silinecek.',
        label: lang('Sil', 'Delete'))) {
      await run(() async {
        await api.delete("/medications/${m['id']}");
        await (await folder("med-${m['id']}")).delete(recursive: true);
        for (final k in ['unit', 'capacity', 'photo']) {
          await prefs.remove('pc.$k.$uid.${m["id"]}');
        }
      });
    }
  }

  Widget photo(RowData m) {
    final f = link == 0 ? prefs.getString('pc.photo.$uid.${m["id"]}') : null;
    final icon = tile(context, symbol(m['form']), _formTint(m['form']));
    if (f == null || !File(f).existsSync()) return icon;
    return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.file(File(f),
            width: 54,
            height: 54,
            cacheWidth: 200,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => icon));
  }

  Widget compact(RowData m) {
    final n = m['stockCount'] as int;
    final cap = math.max(
        1,
        math.max(n,
            link == 0 ? prefs.getInt('pc.capacity.$uid.${m["id"]}') ?? n : n));
    final low = n <= m['stockThreshold'];
    final rs =
        rows(m['reminders']).where((r) => r['isActive'] == true).toList();
    final expiry = DateTime.tryParse(m['expiryDate'] ?? '');
    final tint = low ? _rose : _formTint(m['form']);
    return panel(
        tint,
        InkWell(
            onTap: () async {
              await sheet<void>(
                  context, displayName(m['name']), (c, u) => medCard(m, c));
              edit(() {});
            },
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                photo(m),
                space(10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      bold(displayName(m['name']), 18),
                      note("${m['form']} · ${m['dosage']}"),
                    ])),
                if (link == 0)
                  PopupMenuButton<String>(
                      tooltip: lang('İlaç işlemleri', 'Medicine options'),
                      icon:
                          Icon(Icons.more_horiz_rounded, color: colors.primary),
                      onSelected: (v) {
                        if (v == 'edit') {
                          medicine(m);
                        } else if (v == 'remove') {
                          removeMedicine(m);
                        } else if (v == 'plan') {
                          plan(m['id']);
                        } else {
                          attachments(m).then((_) => edit(() {}));
                        }
                      },
                      itemBuilder: (_) => [
                            PopupMenuItem(
                                value: 'edit',
                                child: Text(lang('Düzenle', 'Edit'))),
                            PopupMenuItem(
                                value: 'plan',
                                child: Text(lang('Plan ekle', 'Add plan'))),
                            PopupMenuItem(
                                value: 'docs',
                                child: Text(lang('Kutu fotoğrafı ve belgeler',
                                    'Box photo and documents'))),
                            PopupMenuItem(
                                value: 'remove',
                                child: Text(lang('Sil', 'Delete'))),
                          ])
              ]),
              if (rs.isNotEmpty)
                note(
                    '${rs.every((r) => r["intervalDays"] == 1 && (r["daysOfWeek"] as List).toSet().length == 7) ? lang("Her gün · ", "Daily · ") : ""}${rs.map((r) => r["time"]).join(" · ")}'),
              if (expiry != null && distance(expiry, now) <= 30)
                bold('SKT • ${dateText(expiry)}', 14, colors.error),
              space(8),
              bold(
                  '$n ${unit(m)} ${lang("kaldı", "left")}${low ? lang(" · Kritik", " · Low") : ""}',
                  15,
                  low ? colors.error : colors.onSurface),
              space(6),
              LinearProgressIndicator(
                  value: n / cap,
                  color: tint,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(5),
                  semanticsLabel: 'Son doldurulan stoğa göre kalan miktar'),
            ])),
        padding: 13);
  }
}
