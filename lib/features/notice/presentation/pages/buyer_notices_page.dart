import 'package:dale_u/core/format/money.dart';
import 'package:dale_u/core/theme/vendor_look.dart';
import 'package:dale_u/features/notice/domain/vendor_notice.dart';
import 'package:dale_u/features/notice/presentation/viewmodels/buyer_notice_view_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Los avisos de sus vendedores: "hoy no hay pan", "paso más tarde".
class BuyerNoticesPage extends StatefulWidget {
  const BuyerNoticesPage({super.key});

  @override
  State<BuyerNoticesPage> createState() => _BuyerNoticesPageState();
}

class _BuyerNoticesPageState extends State<BuyerNoticesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BuyerNoticeViewModel>().markAllRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    final notices = context.watch<BuyerNoticeViewModel>().notices;
    return Theme(
      data: VendorLook.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: VendorLook.background,
        appBar: AppBar(
          backgroundColor: VendorLook.background,
          foregroundColor: VendorLook.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          title: Text('Avisos', style: BuyerLook.title),
        ),
        body: SafeArea(
          child: notices.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'No tienes avisos. Aquí verás si tu panadero no sale, '
                      'pasa más tarde o ya tiene pan.',
                      textAlign: TextAlign.center,
                      style: BuyerLook.body,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: notices.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, index) => _NoticeRow(notice: notices[index]),
                ),
        ),
      ),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.notice});

  final VendorNotice notice;

  @override
  Widget build(BuildContext context) {
    return VendorSurface(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(notice.headline, style: BuyerLook.subtitle),
                const SizedBox(height: 2),
                Text(
                  notice.body,
                  style: BuyerLook.title.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(spokenStamp(notice.createdAt), style: BuyerLook.body),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Borrar aviso',
            icon: Icon(Icons.close, size: 20, color: VendorLook.muted),
            onPressed: () =>
                context.read<BuyerNoticeViewModel>().remove(notice),
          ),
        ],
      ),
    );
  }
}
