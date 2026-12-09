function colour = blend(from, to, share)
%BLEND A colour between two colours: share = 0 gives from, share = 1 gives to.
colour = from * (1 - share) + to * share;
end
