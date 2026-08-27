begin;

select plan(1);
select pass('GreenLedger pgTAP harness is available');
select * from finish();

rollback;
