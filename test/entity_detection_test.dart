import 'package:flutter_test/flutter_test.dart';
import 'package:newsprovider/features/feed/data/datasources/entity_detection_service.dart';
import 'package:newsprovider/features/feed/domain/models/entity_tag.dart';

void main() {
  const service = EntityDetectionService();

  group('EntityDetectionService Tests', () {
    test('Detects Mexico and Economy tags from text', () {
      final tags = service.detectTags(
        title: 'Banxico evalúa el impacto de la inflación en México',
        description: 'Especialistas prevén estabilidad en el peso mexicano y crecimiento del PIB.',
      );

      expect(tags.any((t) => t.id == 'mx' && t.type == EntityType.country), isTrue);
      expect(tags.any((t) => t.id == 'economy' && t.type == EntityType.category), isTrue);
    });

    test('Detects Nvidia, US and Tech tags from corporate AI news', () {
      final tags = service.detectTags(
        title: 'Nvidia reporta ventas récord de chips de inteligencia artificial',
        description: 'La firma en Estados Unidos acelera entregas de la arquitectura Blackwell.',
      );

      expect(tags.any((t) => t.id == 'nvda' && t.type == EntityType.company), isTrue);
      expect(tags.any((t) => t.id == 'us' && t.type == EntityType.country), isTrue);
      expect(tags.any((t) => t.id == 'tech' && t.type == EntityType.category), isTrue);
    });

    test('Detects Federal Reserve, Markets and US tags', () {
      final tags = service.detectTags(
        title: 'La Reserva Federal mantiene tasas sin cambios y Wall Street sube',
        description: 'Jerome Powell destaca solidez en el mercado laboral y la bolsa reacciona al alza.',
      );

      expect(tags.any((t) => t.id == 'fed' && t.type == EntityType.organization), isTrue);
      expect(tags.any((t) => t.id == 'markets' && t.type == EntityType.category), isTrue);
      expect(tags.any((t) => t.id == 'us' && t.type == EntityType.country), isTrue);
    });

    test('Detects OPEC and Energy tags', () {
      final tags = service.detectTags(
        title: 'OPEP ratifica recortes voluntarios en la producción de crudo',
        description: 'El precio del barril de petróleo Brent repunta en los mercados de energía.',
      );

      expect(tags.any((t) => t.id == 'opec' && t.type == EntityType.organization), isTrue);
      expect(tags.any((t) => t.id == 'energy' && t.type == EntityType.category), isTrue);
    });
  });
}
