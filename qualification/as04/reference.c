#include "ocs_raster.h"
RasterResult as04_reference_line(OcsRaster *r,const uint16_t regs[256],
    uint16_t dma,const uint8_t *ram,size_t size,unsigned vpos,uint8_t *row,size_t row_size) {
    return raster_fetch_line(r,regs,dma,ram,size,vpos,row,row_size);
}
