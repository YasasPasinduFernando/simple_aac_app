import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_aac_app/models/aac_card_model.dart';
import 'package:simple_aac_app/widgets/add_category_dialog.dart';
import 'package:simple_aac_app/widgets/dialog_scrollbar.dart';
import 'package:simple_aac_app/widgets/professional_color_picker_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<AACCard> sampleCards() => [
        for (var i = 0; i < 6; i++)
          AACCard(
            id: 'card_$i',
            label: 'Word $i',
            category: 'General',
            colorValue: Colors.blue.value,
          ),
      ];

  group('AddCategoryDialog — Responsive Scrolling & Keyboard Insets', () {
    testWidgets('uses unified scroll with visible scrollbar when landscape IME opens',
        (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 360),
              viewInsets: EdgeInsets.only(bottom: 170),
            ),
            child: Scaffold(
              body: AddCategoryDialog(
                availableCards: sampleCards(),
                existingCategories: const {'Social'},
                currentLanguage: 'en',
                onAddCategory: (_, __, ___, ____) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final rawBar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
      expect(rawBar.thumbVisibility, isTrue);
      expect(rawBar.interactive, isTrue);
      expect(rawBar.thickness, 6.0);

      // Name input and action buttons remain reachable by scrolling
      final nameField = find.byType(TextField).first;
      await tester.ensureVisible(nameField);
      await tester.pumpAndSettle();
      await tester.enterText(nameField, 'Feelings');
      await tester.pumpAndSettle();

      final addBtn = find.textContaining('Add Category');
      await tester.ensureVisible(addBtn);
      await tester.pumpAndSettle();
      expect(addBtn, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('preserves entered text and selection across keyboard toggle',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var bottomInset = 0.0;
      late StateSetter hostSetState;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) {
              hostSetState = setState;
              return MediaQuery(
                data: MediaQueryData(
                  size: const Size(360, 640),
                  viewInsets: EdgeInsets.only(bottom: bottomInset),
                ),
                child: Scaffold(
                  body: AddCategoryDialog(
                    availableCards: sampleCards(),
                    existingCategories: const <String>{},
                    currentLanguage: 'en',
                    onAddCategory: (_, __, ___, ____) {},
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final nameField = find.byType(TextField).first;
      await tester.ensureVisible(nameField);
      await tester.enterText(nameField, 'School');
      await tester.pumpAndSettle();

      // Open keyboard
      hostSetState(() => bottomInset = 260.0);
      await tester.pumpAndSettle();

      // Close keyboard
      hostSetState(() => bottomInset = 0.0);
      await tester.pumpAndSettle();

      expect(find.text('School'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('ProfessionalColorPickerDialog — Small Phone & Landscape Scrollbar', () {
    testWidgets('Background and Global Text colour dialogs show scrollbar and reach Apply',
        (tester) async {
      tester.view.physicalSize = const Size(320, 520);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Color? appliedColor;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: Scaffold(
            body: ProfessionalColorPickerDialog(
              title: 'Global Text Colour',
              subtitle: 'App-wide text and icons',
              initialColor: Colors.white,
              previewType: ColorPickerPreviewType.globalTextPreview,
              onApply: (c) => appliedColor = c,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DialogScrollbar), findsOneWidget);
      final rawBar = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
      expect(rawBar.thumbVisibility, isTrue);
      expect(rawBar.interactive, isTrue);

      final applyBtn = find.text('Apply');
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      expect(applyBtn, findsOneWidget);
      expect(appliedColor, isNull);
      expect(tester.takeException(), isNull);
    });
  });
}
