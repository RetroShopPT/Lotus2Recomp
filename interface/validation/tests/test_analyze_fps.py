import unittest
from analyze_fps import parse,report
class FPS(unittest.TestCase):
    def test_synthetic(self):
        for fps in (50,25):
            text=[f'NEO_FPS time={i}.0 field={1000+i*50} raster={100+i*fps} cycles={i*7093790} rendered={i*120} interpolated={i*70} repeated={i*20} target=120' for i in range(11)]
            r=report(parse(text),1000,1500)
            self.assertEqual(r['raster_per_second'],fps);self.assertEqual(r['field_per_second'],50);self.assertEqual(r['rendered_per_second'],120);self.assertEqual(r['changed_rasters_per_guest_field'],fps/50)
    def test_invalid(self):
        rows=parse(['NEO_FPS time=0 field=50 raster=20 cycles=0 rendered=120 interpolated=100 repeated=0 target=120','NEO_FPS time=1 field=100 raster=70 cycles=1 rendered=130 interpolated=120 repeated=10 target=120'])
        with self.assertRaises(ValueError):report(rows,0,100)
if __name__=='__main__':unittest.main()
