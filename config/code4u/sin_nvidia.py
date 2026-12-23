# GTK dibuja con Vulkan y al abrir su primera ventana revisa todas las gráficas: despertar la NVIDIA tarda ~2 s
# y gasta batería. Lo usan Ajustes y los paneles de la barra (las notificaciones, con code4u/avisos):
#   poner()   antes de cargar GTK: que solo vea las otras gráficas (si hay)
#   quitar()  ya abierta la ventana: las apps que se abran desde ahí sí pueden usar la NVIDIA
import glob, os

_puesta = False


def poner():
    global _puesta
    icd = glob.glob("/usr/share/vulkan/icd.d/*.json")
    otras = [i for i in icd if "nvidia" not in os.path.basename(i)]
    if "VK_DRIVER_FILES" not in os.environ and otras and otras != icd:
        os.environ["VK_DRIVER_FILES"] = ":".join(otras)
        _puesta = True


def quitar():
    global _puesta
    if _puesta:
        os.environ.pop("VK_DRIVER_FILES", None)
        _puesta = False
