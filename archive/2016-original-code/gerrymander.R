
for(i in 1:length(elec2))
{
  c1 <- elec2[i,]
  cdf <- c1@data
  c2 <- c1@polygons[[1]]
  c3 <- c2@Polygons[[1]]
  c4 <- c3@coords
  c5 <- chull(c4)
  c6 <- c4[c5,]
  c6 <- rbind(c6,c6[1,])
  hullpol <- SpatialPolygons(list(Polygons(list(Polygon(c6)), 0)))
  cdf$ConstArea <- gArea(c1)
  cdf$HullArea <- gArea(hullpol)
  cdf$Index <- i
  #cdf$Intersection <- gArea(gIntersection(c1,hullpol))
  if(i==1) gerry <- cdf else
    gerry <- rbind(gerry,cdf)
  print(i)
}

gerry$Ratio <- gerry$ConstArea/gerry$HullArea
gerry <- gerry[,-10]
gerry <- gerry[with(gerry,order(Ratio)),]

par(mfrow=c(4,5), mar=c(1,1,1,1))
for(i in 1:20)
{
  plot(elec2[gerry$Index[i],])
  title(paste(gerry$PC_NAME[i],' ',gerry$ST_NAME[i],' ',round(gerry$Ratio[i]*100,1),'%',sep=''))
}


gstate <- aggregate(cbind(ConstArea,HullArea)~ST_NAME,gerry[gerry$Ratio<1,],sum)
gstate$Ratio <- gstate$ConstArea/gstate$HullArea
gstate <- gstate[with(gstate,order(Ratio)),]


for(i in 1:length(elec3))
{
  c1 <- elec3[i,]
  cdf <- as.data.frame("AN")
  names(cdf) <- "ST_NAME"
  cdf[,1] <- as.character(cdf[,1])
  cdf[1,1] <- as.character(names(c1))
  c2 <- c1@polygons[[1]]
  c3 <- c2@Polygons[[1]]
  c4 <- c3@coords
  c5 <- chull(c4)
  c6 <- c4[c5,]
  c6 <- rbind(c6,c6[1,])
  hullpol <- SpatialPolygons(list(Polygons(list(Polygon(c6)), 0)))
  cdf$ConstArea <- gArea(c1)
  cdf$HullArea <- gArea(hullpol)
  #cdf$Intersection <- gArea(gIntersection(c1,hullpol))
  if(i==1) gerry2 <- cdf else
    gerry2 <- rbind(gerry2,cdf)
  print(i)
}
gerry2$Stateratio <- gerry2$ConstArea/gerry2$HullArea
gstate <- merge(gstate,gerry2[,c("ST_NAME","Stateratio")])
