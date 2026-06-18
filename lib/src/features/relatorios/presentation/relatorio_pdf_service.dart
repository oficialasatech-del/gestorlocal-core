import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../domain/relatorio_data.dart';

class RelatorioPdfService {
  static final _moeda = NumberFormat.simpleCurrency(locale: 'pt_BR');
  static final _dataHora = DateFormat('dd/MM/yyyy HH:mm');

  static final _green = PdfColor.fromHex('#10B981');
  static final _greenLight = PdfColor.fromHex('#D1FAE5');
  static final _red = PdfColor.fromHex('#EF4444');
  static final _redLight = PdfColor.fromHex('#FEE2E2');
  static final _slate = PdfColor.fromHex('#64748B');
  static final _dark = PdfColor.fromHex('#0F172A');
  static final _headerBg = PdfColor.fromHex('#1E293B');
  static final _rowAlt = PdfColor.fromHex('#F8FAFC');
  static final _border = PdfColor.fromHex('#E2E8F0');

  static Future<Uint8List> gerar(RelatorioData dados) async {
    final font = await PdfGoogleFonts.notoSansRegular();
    final fontBold = await PdfGoogleFonts.notoSansBold();

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: fontBold),
        margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        header: (ctx) => _header(dados, fontBold),
        footer: (ctx) => _footer(ctx, font),
        build: (ctx) => [
          pw.SizedBox(height: 12),
          _resumo(dados, font, fontBold),
          pw.SizedBox(height: 20),
          if (dados.fiados.isNotEmpty) ...[
            _sectionTitle('FIADOS EM ABERTO', fontBold),
            pw.SizedBox(height: 6),
            _tabelaFiados(dados.fiados, font, fontBold),
            pw.SizedBox(height: 4),
            _subtotal('Subtotal Fiados', dados.totalFiados, fontBold),
            pw.SizedBox(height: 20),
          ],
          if (dados.emprestimos.isNotEmpty) ...[
            _sectionTitle('EMPRÉSTIMOS EM ABERTO', fontBold),
            pw.SizedBox(height: 6),
            _tabelaEmprestimos(dados.emprestimos, font, fontBold),
            pw.SizedBox(height: 4),
            _subtotal('Subtotal Empréstimos', dados.totalEmprestimos, fontBold),
            pw.SizedBox(height: 20),
          ],
          if (dados.isEmpty)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.all(32),
                child: pw.Text(
                  'Nenhuma conta em aberto no período selecionado.',
                  style: pw.TextStyle(font: font, color: _slate, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );

    return pdf.save();
  }

  static Future<void> compartilhar(RelatorioData dados) async {
    final bytes = await gerar(dados);
    final nome =
        'contas_a_receber_${dados.filtro.name}_${DateFormat('yyyyMMdd').format(dados.geradoEm)}.pdf';
    await Printing.sharePdf(bytes: bytes, filename: nome);
  }

  static Future<void> imprimir(RelatorioData dados) async {
    await Printing.layoutPdf(
      onLayout: (_) async => gerar(dados),
      name: 'Contas a Receber — ${dados.nomeLoja}',
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  static pw.Widget _header(RelatorioData dados, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _border, width: 1)),
      ),
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                dados.nomeLoja,
                style: pw.TextStyle(
                    font: fontBold, fontSize: 15, color: _dark),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Relatório de Contas a Receber  •  ${dados.filtro.label}',
                style: pw.TextStyle(fontSize: 10, color: _slate),
              ),
            ],
          ),
          pw.Text(
            'Gerado em ${_dataHora.format(dados.geradoEm)}',
            style: pw.TextStyle(fontSize: 9, color: _slate),
          ),
        ],
      ),
    );
  }

  // ── Footer ────────────────────────────────────────────────────────────────

  static pw.Widget _footer(pw.Context ctx, pw.Font font) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border, width: 0.5)),
      ),
      padding: const pw.EdgeInsets.only(top: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Caderninho Digital',
            style: pw.TextStyle(font: font, fontSize: 8, color: _slate),
          ),
          pw.Text(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            style: pw.TextStyle(font: font, fontSize: 8, color: _slate),
          ),
        ],
      ),
    );
  }

  // ── Resumo ────────────────────────────────────────────────────────────────

  static pw.Widget _resumo(
      RelatorioData dados, pw.Font font, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _greenLight,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
        border: pw.Border.all(color: _green, width: 0.5),
      ),
      padding: const pw.EdgeInsets.all(14),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
        children: [
          _resumoItem('Total Fiados', _moeda.format(dados.totalFiados),
              font, fontBold),
          _separador(),
          _resumoItem('Total Empréstimos',
              _moeda.format(dados.totalEmprestimos), font, fontBold),
          _separador(),
          _resumoItem('TOTAL GERAL', _moeda.format(dados.totalGeral),
              font, fontBold,
              destaque: true),
          _separador(),
          _resumoItem('Vencidos', '${dados.totalVencidos}', font, fontBold,
              cor: dados.totalVencidos > 0 ? _red : _slate),
        ],
      ),
    );
  }

  static pw.Widget _resumoItem(
    String label,
    String valor,
    pw.Font font,
    pw.Font fontBold, {
    bool destaque = false,
    PdfColor? cor,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
              font: font,
              fontSize: 8,
              color: _slate),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          valor,
          style: pw.TextStyle(
            font: fontBold,
            fontSize: destaque ? 13 : 11,
            color: cor ?? (destaque ? _green : _dark),
          ),
        ),
      ],
    );
  }

  static pw.Widget _separador() {
    return pw.Container(
      height: 32,
      width: 0.5,
      color: _green,
    );
  }

  // ── Section title ─────────────────────────────────────────────────────────

  static pw.Widget _sectionTitle(String titulo, pw.Font fontBold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _headerBg,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: pw.Text(
        titulo,
        style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.white),
      ),
    );
  }

  // ── Tabela Fiados ─────────────────────────────────────────────────────────

  static pw.Widget _tabelaFiados(
    List<RelatorioItemFiado> itens,
    pw.Font font,
    pw.Font fontBold,
  ) {
    const headers = ['Cliente', 'Descrição', 'Valor Original', 'Saldo Devedor', 'Vencimento'];
    const widths = [0.22, 0.28, 0.16, 0.18, 0.16];

    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      children: [
        _tableHeaderRow(headers, widths, fontBold),
        ...itens.asMap().entries.map((entry) {
          final i = entry.key;
          final f = entry.value;
          final bg = f.estaVencido ? _redLight : (i.isOdd ? _rowAlt : PdfColors.white);
          final textColor = f.estaVencido ? _red : _dark;
          return _tableRow(
            [
              f.clienteNome,
              f.descricao,
              _moeda.format(f.valorTotal),
              _moeda.format(f.saldoDevedor),
              f.dataVencimentoFormatada,
            ],
            widths,
            font,
            bg: bg,
            textColor: textColor,
            bold: f.estaVencido,
            fontBold: fontBold,
          );
        }),
      ],
    );
  }

  // ── Tabela Empréstimos ────────────────────────────────────────────────────

  static pw.Widget _tabelaEmprestimos(
    List<RelatorioItemEmprestimo> itens,
    pw.Font font,
    pw.Font fontBold,
  ) {
    const headers = ['Cliente', 'Descrição', 'Principal', 'Juros', 'Total', 'Vencimento'];
    const widths = [0.20, 0.24, 0.14, 0.12, 0.14, 0.16];

    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      children: [
        _tableHeaderRow(headers, widths, fontBold),
        ...itens.asMap().entries.map((entry) {
          final i = entry.key;
          final e = entry.value;
          final bg = e.estaVencido ? _redLight : (i.isOdd ? _rowAlt : PdfColors.white);
          final textColor = e.estaVencido ? _red : _dark;
          return _tableRow(
            [
              e.clienteNome,
              e.descricao,
              _moeda.format(e.valorPrincipalAtual),
              _moeda.format(e.jurosCicloAtual),
              _moeda.format(e.totalAReceber),
              e.dataVencimentoFormatada,
            ],
            widths,
            font,
            bg: bg,
            textColor: textColor,
            bold: e.estaVencido,
            fontBold: fontBold,
          );
        }),
      ],
    );
  }

  // ── Table helpers ─────────────────────────────────────────────────────────

  static pw.TableRow _tableHeaderRow(
    List<String> headers,
    List<double> widths,
    pw.Font fontBold,
  ) {
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: _headerBg),
      children: headers.asMap().entries.map((e) {
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(
            e.value,
            style: pw.TextStyle(
                font: fontBold, fontSize: 8, color: PdfColors.white),
          ),
        );
      }).toList(),
    );
  }

  static pw.TableRow _tableRow(
    List<String> cells,
    List<double> widths,
    pw.Font font, {
    required PdfColor bg,
    required PdfColor textColor,
    required bool bold,
    required pw.Font fontBold,
  }) {
    return pw.TableRow(
      decoration: pw.BoxDecoration(color: bg),
      children: cells.map((cell) {
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: pw.Text(
            cell,
            style: pw.TextStyle(
              font: bold ? fontBold : font,
              fontSize: 8,
              color: textColor,
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Subtotal ──────────────────────────────────────────────────────────────

  static pw.Widget _subtotal(String label, double valor, pw.Font fontBold) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      padding: const pw.EdgeInsets.only(right: 8, top: 4),
      child: pw.Text(
        '$label: ${_moeda.format(valor)}',
        style: pw.TextStyle(font: fontBold, fontSize: 10, color: _dark),
      ),
    );
  }
}
