import tensorflow as tf
import numpy as np
from PIL import Image

# Cargar modelo
interpreter = tf.lite.Interpreter(model_path="assets/model.tflite")
interpreter.allocate_tensors()

input_details = interpreter.get_input_details()
output_details = interpreter.get_output_details()

print("="*50)
print("DETALLES DEL MODELO")
print("="*50)
print("Input dtype:", input_details[0]['dtype'])
print("Input quantization:", input_details[0]['quantization'])
print("Output dtype:", output_details[0]['dtype'])
print("Output quantization:", output_details[0]['quantization'])
print()

# Pide al usuario la ruta de la imagen
img_path = input("Ingresa la ruta completa de la imagen (o presiona Enter para usar 'test_piedra.jpg'): ").strip()
if not img_path:
    img_path = "test_piedra.jpg"

try:
    # Cargar imagen
    img = Image.open(img_path).convert('RGB')
    print(f"✅ Imagen cargada: {img.size}")
    
    # Crop cuadrado centrado (igual que en la app)
    width, height = img.size
    crop_size = min(width, height)
    left = (width - crop_size) // 2
    top = (height - crop_size) // 2
    img = img.crop((left, top, left + crop_size, top + crop_size))
    
    # Redimensionar a 224x224
    img = img.resize((224, 224))
    img_array = np.array(img, dtype=np.uint8)  # ← UINT8, valores 0-255
    
    print(f"📐 Imagen procesada: {img_array.shape}, dtype: {img_array.dtype}")
    print(f"   Min: {img_array.min()}, Max: {img_array.max()}")
    
    # Input como uint8 sin normalizar (TFLite lo hace internamente)
    input_data = np.expand_dims(img_array, axis=0)
    
    interpreter.set_tensor(input_details[0]['index'], input_data)
    interpreter.invoke()
    output_data = interpreter.get_tensor(output_details[0]['index'])
    
    print()
    print("="*50)
    print("RESULTADO")
    print("="*50)
    print("Output raw (uint8):", output_data)
    
    # Dequantizar output si es necesario
    if output_details[0]['dtype'] == np.uint8:
        scale, zero_point = output_details[0]['quantization']
        output_float = scale * (output_data.astype(np.float32) - zero_point)
        print("Output dequantizado:", output_float)
    else:
        output_float = output_data
    
    pred_idx = np.argmax(output_float)
    labels = ['Piedra', 'Papel', 'Tijeras']
    
    print()
    print(f"🎯 Predicción: {labels[pred_idx]}")
    print(f"   Confianzas: Piedra={output_float[0][0]:.3f}, Papel={output_float[0][1]:.3f}, Tijeras={output_float[0][2]:.3f}")
    
except FileNotFoundError:
    print(f"❌ No se encontró la imagen: {img_path}")
except Exception as e:
    print(f"❌ Error: {e}")
    import traceback
    traceback.print_exc()