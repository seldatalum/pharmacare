part of 'care.dart';

String stateText(Dose d) => switch (d.state) {
      'taken' => 'Alındı',
      'skipped' => 'Atlandı',
      'snoozed' => 'Ertelendi',
      _ => 'Yanıtsız'
    };

extension Journal on _Care {
  Future<void> report(Stats s) async {
    try {
      final font =
          pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
      final pdf =
          pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
      final title = '$person • ${dateText(from)} – ${dateText(until)}';
      final records = s.events;
      pdf.addPage(pw.MultiPage(
          maxPages: 400,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          header: (c) => pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 14),
              padding: const pw.EdgeInsets.all(13),
              width: double.infinity,
              color: PdfColors.teal900,
              child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('PharmaCare   /   İlaç takip raporu',
                        style:
                            pw.TextStyle(color: PdfColors.white, fontSize: 17)),
                    pw.SizedBox(height: 6),
                    pw.Text(title,
                        style:
                            pw.TextStyle(color: PdfColors.teal50, fontSize: 10))
                  ])),
          footer: (c) => pw.Text(
              'Kişisel kayıt • Klinik doğrulama içermez     ${c.pageNumber} / ${c.pagesCount}',
              style: const pw.TextStyle(fontSize: 9)),
          build: (c) => [
                pw.Text(s.summary),
                pw.SizedBox(height: 8),
                pw.Text(
                    'Uyum = alınan / zamanı gelen planlar. Yanıtsız kayıtlar kesin olarak atlandığı anlamına gelmez.',
                    style: const pw.TextStyle(fontSize: 9)),
                pw.SizedBox(height: 15),
                if (records.isNotEmpty)
                  pw.TableHelper.fromTextArray(
                      headerDecoration:
                          const pw.BoxDecoration(color: PdfColors.teal100),
                      headerStyle: pw.TextStyle(font: font, fontSize: 9),
                      cellStyle: pw.TextStyle(font: font, fontSize: 9),
                      oddRowDecoration:
                          const pw.BoxDecoration(color: PdfColors.grey100),
                      border: null,
                      headers: [
                        'Plan',
                        'İlaç ve form',
                        'Birim',
                        'Durum',
                        'Kayıt zamanı'
                      ],
                      data: [
                        for (final d in records)
                          [
                            '${day(d.at)}\n${clock(d.at)}',
                            "${d.med['name']}\n${d.med['form']} ${d.med['dosage']}",
                            "${d.log?['amount'] ?? d.r['dosageAmount']}",
                            stateText(d),
                            d.log == null
                                ? '—'
                                : DateTime.parse(d.log!['loggedAt'])
                                    .toLocal()
                                    .toString()
                                    .substring(0, 16)
                          ]
                      ])
              ]));
      final bytes = await pdf.save();
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (c) => Scaffold(
                  appBar: AppBar(title: const Text('Rapor önizleme')),
                  body: PdfPreview(
                      pdfFileName: 'PharmaCare-${day(until)}.pdf',
                      build: (_) => bytes,
                      canChangePageFormat: false,
                      canChangeOrientation: false,
                      allowSharing: true))));
    } catch (_) {
      say('PDF oluşturulamadı. Tarih aralığını kısaltmayı dene.');
    }
  }

  Future<void> range() async {
    final result = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: now,
        initialDateRange: DateTimeRange(start: from, end: until),
        helpText: 'Rapor aralığı',
        saveText: 'Uygula');
    if (result != null) {
      if (result.duration.inDays > 365) {
        say('Tek rapor en fazla 366 gün olabilir.');
        return;
      }
      edit(() {
        from = result.start;
        until = result.end;
      });
    }
  }

  List<Widget> journal() {
    final s = Stats(timeline(meds, from, until), now);
    final n = distance(until, from) + 1;
    final step = n > 31 ? (n / 12).ceil() : 1;
    final count = n == 1 ? 6 : (n / step).ceil();
    final buckets = List.generate(count, (_) => <Dose>[]);
    for (final d in s.events) {
      buckets[n == 1 ? d.at.hour ~/ 4 : distance(d.at, from) ~/ step].add(d);
    }
    final peak = buckets.fold<int>(1, (prev, l) => math.max(prev, l.length));
    final m0 = DateTime(until.year, until.month);
    final all = timeline(meds, m0, DateTime(until.year, until.month + 1, 0));
    final details = s.events.reversed.toList();
    return [
      section('Takip raporu', 'Tarih seç', range),
      note('${dateText(from)} — ${dateText(until)}'),
      gap,
      Wrap(spacing: 6, children: [
        for (final p in {1: 'Günlük', 7: 'Haftalık', 30: 'Aylık'}.entries)
          ChoiceChip(
              label: Text(p.value),
              selected: n == p.key,
              onSelected: (_) => edit(() {
                    until = midnight(now);
                    from = shift(now, 1 - p.key);
                  }))
      ]),
      gap,
      panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        note('Zamanı gelen dozlarda uyum'),
        bold(s.rate, 40, colors.primary),
        gap,
        Wrap(spacing: 16, runSpacing: 6, children: [
          bold('${s.taken} alındı', 15, colors.primary),
          bold('${s.skipped} atlandı', 15, colors.error),
          bold('${s.missed} yanıtsız', 15, colors.onSurfaceVariant)
        ]),
        gap,
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (int i = 0; i < count; i++)
                Builder(builder: (c) {
                  final b = Stats(buckets[i], now);
                  final text = n == 1
                      ? '${two(i * 4)}h'
                      : step == 1
                          ? '${shift(from, i).day}'
                          : '${i * step + 1}+';
                  return Tooltip(
                      message:
                          '${dateText(shift(from, n == 1 ? 0 : i * step))} • ${b.summary}',
                      child: SizedBox(
                          width: 41,
                          child: Column(children: [
                            Text('${b.events.length}'),
                            space(5),
                            Container(
                                width: 19,
                                height: 112,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                    color: colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(7)),
                                child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      for (final p in [
                                        (b.missed, colors.onSurfaceVariant),
                                        (b.skipped, colors.error),
                                        (b.taken, colors.primary)
                                      ])
                                        Container(
                                            height: 111 * p.$1 / peak,
                                            color: p.$2)
                                    ])),
                            space(4),
                            note(text)
                          ])));
                })
            ])),
        gap,
        note(n == 1
            ? 'Dört saatlik dilimler'
            : step > 1
                ? 'Her sütun $step günlük bir aralık gösterir.'
                : 'Her sütun bir günü gösterir.'),
        const Divider(height: 30),
        Text(s.summary),
        gap,
        note(
            'Yanıt yoksa ilaç alınmamış sayılmaz. Uyum, kaydedilen alımların zamanı gelen planlara oranıdır.'),
        gap,
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              onPressed: () => report(s),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF raporu')),
          IconButton(
              tooltip: 'Özeti dinle',
              onPressed: () => speak(s.summary),
              icon: const Icon(Icons.volume_up_outlined))
        ])
      ])),
      section('${months[until.month - 1]} ${until.year}'),
      panel(GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final w in weekdays) Center(child: FittedBox(child: note(w))),
            for (int i = 1; i < m0.weekday; i++) const SizedBox(),
            for (int i = 1;
                i <= DateTime(until.year, until.month + 1, 0).day;
                i++)
              Builder(builder: (c) {
                final date = DateTime(m0.year, m0.month, i);
                final daily =
                    Stats(all.where((d) => d.at.day == i).toList(), now);
                final full = daily.taken == daily.events.length;
                return InkWell(
                    onTap: () => edit(() {
                          focus = date;
                          index = 0;
                        }),
                    child: Container(
                        alignment: Alignment.center,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                            color: daily.events.isEmpty
                                ? null
                                : full
                                    ? colors.primaryContainer
                                    : colors.errorContainer,
                            borderRadius: BorderRadius.circular(11)),
                        child: Text('$i',
                            style: TextStyle(
                                color: daily.events.isEmpty
                                    ? colors.onSurface
                                    : full
                                        ? colors.onPrimaryContainer
                                        : colors.onErrorContainer))));
              })
          ])),
      note(
          'Yeşil günlerde tüm kayıtlar alındı. Diğer renkli günlerde eksik veya atlanan kayıt var. Günün planını görmek için dokun.'),
      section('Kayıtlar • ${details.length}'),
      if (details.isEmpty) panel(note('Bu aralıkta kayıt yok.')),
      for (final d in details.take(50))
        panel(
            ListTile(
                title: Text(d.med['name']),
                subtitle: Text('${dateText(d.at)} • ${clock(d.at)}'),
                trailing: Text(stateText(d))),
            padding: 0),
      if (details.length > 50)
        note('Son 50 kayıt gösteriliyor. PDF seçili aralığın tamamını içerir.')
    ];
  }
}
