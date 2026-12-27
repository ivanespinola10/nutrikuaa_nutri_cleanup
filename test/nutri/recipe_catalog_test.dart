import 'package:flutter_test/flutter_test.dart';
import 'package:nutrikuaa_app/nutri/application/official_food_search_aliases.dart';
import 'package:nutrikuaa_app/nutri/application/regional_catalog.dart';

void main(){
  test('Spanish flour prefix and multiword searches',(){
    expect(OfficialFoodSearchAliases.forOfficialCatalog('har'),'flour');
    expect(OfficialFoodSearchAliases.forOfficialCatalog('Harina de trigo'),'flour wheat');
  });
  test('regional search ranks ingredient names before embedded terms',()async{
    final catalog=TestRegional();
    final result=await catalog.search('har',1);
    expect(result.single.name,'Harina de trigo');
    expect((await catalog.search('har',1,offset:1)).single.name,'Arroz harina');
    expect((await catalog.search('har',5,favorites:{'latam-1'})).single.name,'Arroz harina');
  });
}
class TestRegional extends RegionalCatalog {
  @override
  Future<List<dynamic>> get rows async=>[
    for(final name in ['Arroz harina','Harina de trigo'])
      [name.startsWith('A')?'1':'2',name,'prueba','cereales',name.toLowerCase(),100,1,2,3,null,null,null,null]
  ];
}
