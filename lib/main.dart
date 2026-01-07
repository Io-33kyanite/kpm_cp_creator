import 'dart:math';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_popup/extension_api.dart';
import 'package:flutter_map_marker_popup/flutter_map_marker_popup.dart';
import 'package:image_picker_web/image_picker_web.dart';
// import 'zoom_and_add_buttons_plugin_option.dart';
import 'package:latlong2/latlong.dart';
import 'dart:ui' as ui;
import 'dart:async';
import 'package:proj4dart/proj4dart.dart' as proj4;

void main() {
  runApp(const MyApp());
}


class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  LatLng? _selectingGeoLocation;
  LatLng? _selectingImagePosition;

  int _cpIdx = 0;
  Marker? _selectingGeoMarker;
  Marker? _selectingImageMarker;
  List<Marker> _selectedGeoMarkers = [];
  List<Marker> _selectedImageMarkers = [];
  PopupController _geoPopupController = PopupController();
  PopupController _imagePopupController = PopupController();

  Key? _popupingGeoMarkerKey;
  Key? _popupingImageMarkerKey;

  double _imageHeight = 0.0;
  double _imageWidth = 0.0;
  final List<OverlayImage> _overlayImages = [];
  final MapController _imageMapController = MapController();

  final TextEditingController _outputTextFieldController = TextEditingController();

  ui.Image? _illustratedMaps;
  Image? _illustratedMapsWidget;

  // final imageFileState = useState<PlatformFile?>(null);

  @override
  void initState() {
    super.initState();

  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Display JSON',
              icon: const Icon(Icons.description),
              onPressed: () => _showControlPointsDialog(context),
            ),
            title: const Text(
              'KoPpoMai Control Point Creator / ジオリファレンサー',
              style: TextStyle(fontSize: 33),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: _buildMapsAreasRow(),
              ),
              _buildResultArea(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadImage() async {
    if (_illustratedMaps == null) {
      return;
    }

    // final image = await _getImageInfo('images/basemap.png');
    final image = _illustratedMaps!;
    setState(() {
      _imageHeight = image.height.toDouble();
      _imageWidth = image.width.toDouble();
      final double aspectRatio = _imageWidth / _imageHeight;
      print('imageHeight: $_imageHeight, imageWidth: $_imageWidth, aspectRatio: $aspectRatio');

      final LatLng _southWest = CrsSimple().pointToLatLng(CustomPoint(0, 0), _imageMapController.zoom)!;
      final LatLng _northEast = CrsSimple().pointToLatLng(CustomPoint(_imageWidth, _imageHeight), _imageMapController.zoom)!;

      _imageMapController.fitBounds(LatLngBounds(_southWest, _northEast));
      
      print('northEast: $_northEast, southWest: $_southWest');
      print('view: northEast: ${_imageMapController.bounds!.northEast}, southWest: ${_imageMapController.bounds!.southWest}');
      print('map zoom: ${_imageMapController.zoom}');


      _overlayImages.add(
        OverlayImage(
          bounds: LatLngBounds(_southWest, _northEast),
          // gaplessPlayback: false,
          opacity: 1.0,
          imageProvider: _illustratedMapsWidget!.image,
        ),
      );
    });
  }

  void _uploadImage() async {
    try {
      final Image? image = await ImagePickerWeb.getImageAsWidget();
      if (image != null) {
        final ui.Image uiImage = await _convertImageProviderToUIImage(image.image);
        setState(() {
          _illustratedMaps = uiImage;
          _illustratedMapsWidget = image;
        });
      }
    } catch(e) {
      print(e);
    }
  }


  Future<ui.Image> _convertImageProviderToUIImage(ImageProvider imageProvider) async {
    final Completer<ui.Image> completer = Completer();
    final ImageStream stream = imageProvider.resolve(ImageConfiguration.empty);
    final ImageStreamListener listener = ImageStreamListener(
      (ImageInfo info, bool _) => completer.complete(info.image),
    );
    stream.addListener(listener);
    final ui.Image image = await completer.future;
    stream.removeListener(listener);
    return image;
  }

  // Future<ui.Image> _getImageInfo(String imagePath) async {
  //   final Completer<ui.Image> completer = Completer();
  //   final ImageStream stream = AssetImage(imagePath).resolve(ImageConfiguration.empty);
  //   final ImageStreamListener listener = ImageStreamListener(
  //     (ImageInfo info, bool _) => completer.complete(info.image),
  //   );
  //   stream.addListener(listener);
  //   final ui.Image image = await completer.future;
  //   stream.removeListener(listener);
  //   return image;
  // }
  

  void _addNewControlPoint() {
    if (_selectingGeoLocation == null || _selectingImagePosition == null) {
      
      return;
    }
    
    final Marker geoMarker = Marker(
      key: Key('$_cpIdx'),
      width: 25.0,
      height: 25.0,
      point: _selectingGeoLocation!,
      child: Image.asset('images/cp-selected.png')
    );
    final Marker imageMarker = Marker(
      key: Key('$_cpIdx'),
      width: 25.0,
      height: 25.0,
      point: _selectingImagePosition!,
      child: Image.asset('images/cp-selected.png')
    );
    _cpIdx++;
      
    setState(() {
      _selectedGeoMarkers.add(geoMarker);
      _selectedImageMarkers.add(imageMarker);
      _outputTextFieldController.text = _updateOutputTextField();

      _selectingGeoLocation = null;
      _selectingImagePosition = null;
      _selectingGeoMarker = null;
      _selectingImageMarker = null;
    });
  }

  String _updateOutputTextField() {

    List<Map<String, dynamic>> coordinates = [];

    for (int i = 0; i < _selectedGeoMarkers.length; i++) {
      coordinates.add({
        'geo': [
          _selectedGeoMarkers[i].point.latitude,
          _selectedGeoMarkers[i].point.longitude
        ],
        'img': [
          // 座標変換
          CrsSimple().latLngToPoint(_selectedImageMarkers[i].point, 8).x,
          CrsSimple().latLngToPoint(_selectedImageMarkers[i].point, 8).y,
          // _selectedImageMarkers[i].point.latitude,
          // _selectedImageMarkers[i].point.longitude
        ]
      });
    }
    var encoder = JsonEncoder.withIndent('  ');
    var prettyJson = encoder.convert(coordinates);
    return prettyJson;
  }

  // Future<void> selectImage() async {
  //   // file_pickerのライブラリを使用してファイルを取得
  //   var result = await FilePicker.platform.pickFiles();
  //   if (result != null) {
  //     imageFileState.value = result.files.first;
  //   } else {
  //       // User canceled the picker
  //   }
  // }

  void _showControlPointsDialog(BuildContext context) {
    final bool hasControlPoints = _selectedGeoMarkers.isNotEmpty;
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text(
          '以下のコードをcontrolPoints.jsonに貼り付けてください。\nPlease copy and paste the following code into controlPoints.json.',
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        content: SizedBox(
          width: 640,
          child: hasControlPoints
              ? TextFormField(
                  controller: _outputTextFieldController,
                  readOnly: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  maxLines: 20,
                  minLines: 10,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(0),
                      borderSide: const BorderSide(
                        width: 2,
                        color: Colors.green,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(0),
                      borderSide: const BorderSide(
                        width: 2,
                        color: Colors.green,
                      ),
                    ),
                  ),
                )
              : Container(
                  constraints: const BoxConstraints(minHeight: 240),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(
                      width: 2,
                      color: Colors.green,
                    ),
                  ),
                  alignment: Alignment.topLeft,
                  child: const Text(
                    'ヒント: まずは4つ以上、コントロールポイントを設定してみよう\nHint: First, set at least 4 control points.',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
        ),
        actions: [
          ElevatedButton.icon(
            onPressed: hasControlPoints
                ? () {
                    Clipboard.setData(
                      ClipboardData(text: _outputTextFieldController.text),
                    );
                  }
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.copy),
            label: const Text('コピー / Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('閉じる / Close'),
          ),
        ],
      ),
    );
  }


  Widget _buildMapsAreasRow() {
    return Row(
      children: [
        Expanded(
          child: _buildWebMapsArea(),
        ),
        Expanded(
          child: _illustratedMaps == null
          ? ElevatedButton(
              onPressed: () {
                _uploadImage();
              },
              child: Text('イラスト地図をアップロード', style: TextStyle(fontSize: 20))
            )
          // : Text(_illustratedMaps!.height.toString()),
          : _buildIllustratedMapsArea(),
        ),
      ],
    );

  }

  Widget _buildWebMapsArea() {
    return FlutterMap(
      mapController: MapController(),
      options: MapOptions(
        initialCenter: LatLng(39.727118396415406, 140.1341477825799),
        initialZoom: 17.0,
        onTap: (tapPosition, latLng) {
          setState(() {
            _selectingGeoLocation = latLng;

            _selectingGeoMarker = Marker(
              width: 25.0,
              height: 25.0,
              point: latLng,
              child: Image.asset('images/cp-selecting.png')
            );

            _geoPopupController.hideAllPopups();
            _imagePopupController.hideAllPopups();
            _popupingGeoMarkerKey = null;
            _popupingImageMarkerKey = null;
          });
        },
      ),
      children: [
        TileLayer(
          urlTemplate: "https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png",
        ),
        MarkerLayer(markers: [
          if (_selectingGeoMarker != null) _selectingGeoMarker!,
        ]),
        PopupMarkerLayer(
          options: PopupMarkerLayerOptions(
            popupController: _geoPopupController,
            markers: _selectedGeoMarkers,
            popupDisplayOptions: PopupDisplayOptions(
              builder: (context, marker) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Container(
                      width: 215,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: SizedBox(
                              width: 100,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  for (int i = 0; i < _selectedGeoMarkers.length; i++) {
                                    if (_selectedGeoMarkers[i].key == marker.key) {
                                      setState(() {
                                        _selectedGeoMarkers.removeAt(i);
                                        _outputTextFieldController.text = _updateOutputTextField();
                                      });
                                      break;
                                    }
                                  }
                                  for (int i = 0; i < _selectedImageMarkers.length; i++) {
                                    if (_selectedImageMarkers[i].key == marker.key) {
                                      setState(() {
                                        _selectedImageMarkers.removeAt(i);
                                        _outputTextFieldController.text = _updateOutputTextField();
                                      });
                                      break;
                                    }
                                  }
                                  _geoPopupController.hideAllPopups();
                                  _imagePopupController.hideAllPopups();
                                  _popupingGeoMarkerKey = null;
                                  _popupingImageMarkerKey = null;
                                },
                                child: Text('削除する', style: TextStyle(fontSize: 13)),
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              width: 100, // ボタンの間の隙間
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  _geoPopupController.hideAllPopups();
                                  _imagePopupController.hideAllPopups();
                                  _popupingGeoMarkerKey = null;
                                  _popupingImageMarkerKey = null;
                                },
                                child: Text('キャンセル', style: TextStyle(fontSize: 11)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            onPopupEvent: (event, selectedMarkers) {
              if (selectedMarkers.isNotEmpty) {
                print("popup! --> ID=${selectedMarkers[0].key}");
                _popupingGeoMarkerKey = selectedMarkers[0].key;

                // すでにイラストマップ上で、対応するマーカーが選択されていたら処理を終了する。
                if (_popupingGeoMarkerKey == _popupingImageMarkerKey) {
                  print("ID=$_popupingImageMarkerKey has already been popuped.");
                  return;
                }
                // もし，イラストマップ上で他のマーカーが選択されていたら，そのポップアップを非表示にする。
                // if (_popupingImageMarkerIdx != -1) {
                //   _imagePopupController.hideAllPopups();
                //   _popupingImageMarkerIdx = -1;
                // }
                // 対応するイラストマップ上のマーカーのポップアップも表示する。
                for (int i=0; i<_selectedImageMarkers.length; i++) {
                  if (_selectedImageMarkers[i].key == selectedMarkers[0].key) {
                    print("Key=${selectedMarkers[0].key} will also be popuped.");
                    _imagePopupController.showPopupsOnlyFor([_selectedImageMarkers[i]]);
                    return;
                  }
                }
              } else {
                print("popup will be disappeared.");
                if (_popupingImageMarkerKey != null) {
                  for (int i=0; i<_selectedImageMarkers.length; i++) {
                    if (_selectedImageMarkers[i].key == _popupingImageMarkerKey) {
                      _imagePopupController.hidePopupsOnlyFor([_selectedImageMarkers[i]]);
                      _popupingImageMarkerKey = null;
                      break;
                    }
                  }
                }
              }
            },
          ),
        ),
        // MarkerLayer(markers: _selectedGeoMarkers),
        SimpleAttributionWidget(
          source: Text('OpenStreetMap contributors'),
        ),
      ],
    );
  }

  Widget _buildIllustratedMapsArea() {
    return Stack(
      children: [

        FlutterMap(
          mapController: _imageMapController,
            options: MapOptions(
              initialCenter: LatLng(0.0, 0.0),
              initialZoom: 8,
              minZoom: 5,
              maxZoom: 9,
              crs: CrsSimple(),
              onMapReady: () {
                _loadImage();
              },
              onTap: (tapPosition, latLng) {
                setState(() {
                  _selectingImagePosition = latLng;
                  _selectingImageMarker = Marker(
                    width: 25.0,
                    height: 25.0,
                    point: latLng,
                    child: Image.asset('images/cp-selecting.png')
                  );
                  _geoPopupController.hideAllPopups();
                  _imagePopupController.hideAllPopups();
                  _popupingGeoMarkerKey = null;
                  _popupingImageMarkerKey = null;
                });
                
              },
            ),
            children: [
              OverlayImageLayer(
                overlayImages: _overlayImages,
              ),
              MarkerLayer(markers: [
                if (_selectingImageMarker != null) _selectingImageMarker!,
              ]),
              PopupMarkerLayer(
                options: PopupMarkerLayerOptions(
                  popupController: _imagePopupController,
                  markers: _selectedImageMarkers,
                  popupDisplayOptions: PopupDisplayOptions(
                    builder: (context, marker) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Container(
                            width: 215,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    width: 100,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        for (int i = 0; i < _selectedGeoMarkers.length; i++) {
                                          if (_selectedGeoMarkers[i].key == marker.key) {
                                            setState(() {
                                              _selectedGeoMarkers.removeAt(i);
                                              _outputTextFieldController.text = _updateOutputTextField();
                                            });
                                            break;
                                          }
                                        }
                                        for (int i = 0; i < _selectedImageMarkers.length; i++) {
                                          if (_selectedImageMarkers[i].key == marker.key) {
                                            setState(() {
                                              _selectedImageMarkers.removeAt(i);
                                              _outputTextFieldController.text = _updateOutputTextField();
                                            });
                                            break;
                                          }
                                        }

                                        _geoPopupController.hideAllPopups();
                                        _imagePopupController.hideAllPopups();
                                        _popupingGeoMarkerKey = null;
                                        _popupingImageMarkerKey = null;
                                      },
                                      child: Text('削除する', style: TextStyle(fontSize: 13)),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: SizedBox(
                                    width: 100, // ボタンの間の隙間
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blue,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        _geoPopupController.hideAllPopups();
                                        _imagePopupController.hideAllPopups();
                                        _popupingGeoMarkerKey = null;
                                        _popupingImageMarkerKey = null;
                                      },
                                      child: Text('キャンセル', style: TextStyle(fontSize: 11)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  onPopupEvent: (event, selectedMarkers) {
                    if (selectedMarkers.isNotEmpty) {
                      _popupingImageMarkerKey = selectedMarkers[0].key;
                      if (_popupingGeoMarkerKey == _popupingImageMarkerKey) {
                        return;
                      }
                      // 対応するウェブマップ上のマーカーが非表示の時、そのポップアップも表示する。
                      for (int i=0; i<_selectedGeoMarkers.length; i++) {
                        if (_selectedGeoMarkers[i].key == selectedMarkers[0].key) {
                          _geoPopupController.showPopupsOnlyFor([_selectedGeoMarkers[i]]);
                        }
                      }
                    } else {
                      print("popup will be disappeared.");
                      if (_popupingGeoMarkerKey != null) {
                        for (int i=0; i<_selectedGeoMarkers.length; i++) {
                          if (_selectedGeoMarkers[i].key == _popupingGeoMarkerKey) {
                            _geoPopupController.hidePopupsOnlyFor([_selectedGeoMarkers[i]]);
                            _popupingGeoMarkerKey = null;
                            return;
                          }
                        }
                      }
                    }
                  },
                ),
              ),
            ],
        ),
      ],
    );
  }


  Widget _buildSelectingStatusArea() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_selectingGeoLocation != null)
          Text(
            'Geo Coords ... lat: ${_selectingGeoLocation!.latitude.toStringAsFixed(5)}, lon: ${_selectingGeoLocation!.longitude.toStringAsFixed(5)}',
            style: TextStyle(fontSize: 20),
          )
        else
          Text(
            'ウェブマップ上の地点が選択されていません。/ No point selected on the web map.',
            style: TextStyle(fontSize: 20),
          ),

        if (_selectingImagePosition != null)
          Text(
            'Image Coords ... x: ${CrsSimple().latLngToPoint(_selectingImagePosition!, 8).x.toStringAsFixed(3)}, y: ${CrsSimple().latLngToPoint(_selectingImagePosition!, 8).y.toStringAsFixed(3)}',
            style: TextStyle(fontSize: 20),
          )
        else
          Text(
            'イラストマップ上の地点が選択されていません。/ No point selected on the illustrated map.',
            style: TextStyle(fontSize: 20),
          ),

          ElevatedButton(
            onPressed: (_selectingGeoLocation==null || _selectingImagePosition==null) ? null: () {
              _addNewControlPoint();
                  
            },
            child: Text('追加する / Add', style: TextStyle(fontSize: 20)),
          ),
      ],
    );
  }

  Widget _buildResultArea() {
    // if (_selectingImagePosition != null) {
    //   Point point = CrsSimple().latLngToPoint(_selectingImagePosition!, 8);
    // }

    return Container(
      height: 150,
      color: Colors.grey[200],
      alignment: Alignment.topLeft,
      child: _buildSelectingStatusArea(),
    );
  }

}
