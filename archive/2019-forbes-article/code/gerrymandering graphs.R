ind %>% mutate(Area=as.numeric(st_area(geometry)), HullArea=as.numeric(st_area(st_convex_hull(geometry))), GerryIndex=Area/HullArea, NumComp=sapply(geometry, length), Label=paste(PC_NAME, scales::percent(GerryIndex))) %>% mutate(CHull=st_convex_hull(geometry)) %>% as_tibble() %>% select(ST_NAME, PC_NAME, GerryIndex) %>% group_by(ST_NAME) %>% summarise(Average=mean(GerryIndex), Num=n()) %>% arrange(Average) -> gerrystate

ind %>% mutate(Area=as.numeric(st_area(geometry)), HullArea=as.numeric(st_area(st_convex_hull(geometry))), GerryIndex=Area/HullArea, NumComp=sapply(geometry, length), Label=paste(PC_NAME, scales::percent(GerryIndex))) %>% mutate(CHull=st_convex_hull(geometry)) %>% filter(NumComp==1) %>% arrange(GerryIndex) %>% head(12) -> mostg


pdf('most gerrymandered.pdf', 6, 6)

for(i in 1:6)
  print(ind %>% filter(ST_NAME== mostg$ST_NAME[i]) %>% ggplot() + geom_sf(aes(fill=PC_NAME==mostg$PC_NAME[i])) + theme_minimal() + theme(legend.position = 'none') + ggtitle(paste(str_to_title(mostg$PC_NAME[i]), ' (', str_to_title(mostg$ST_NAME[i]), ') : ', scales::percent(mostg$GerryIndex[i]), sep='')) + scale_fill_manual(values=c('white', 'red')))

dev.off()

gerrystate <- gerrystate %>% filter(Num>=10 ) %>% arrange(Average)

pdf('most gerrymandered states.pdf', 6, 6)

for(i in c(1,2,17,18))
  print(ind %>% filter(ST_NAME== gerrystate$ST_NAME[i]) %>% ggplot() + geom_sf() + theme_minimal() + ggtitle(paste(str_to_title(gerrystate$ST_NAME[i]), ': ', scales::percent(gerrystate$Average[i]), sep='')) ) 

dev.off()

